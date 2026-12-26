import { GetParameterCommand, SSMClient } from "@aws-sdk/client-ssm";
import { localized } from "@rolust/core";

import { ApiError, ConfigurationError, awsErrorDetail } from "./errors.js";

const UTC_ISO = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{3})?Z$/;

export class TrialExpiredError extends ApiError {
  constructor() {
    super(403, "TrialExpired", localized("trial.expired", {}));
  }
}

export class TrialUnavailableError extends ApiError {
  constructor(detail: string | null, cause?: unknown) {
    super(503, "TrialUnavailable", localized("trial.unavailable", { detail }), {
      retryable: true,
      cause,
    });
  }
}

export function loadTrialEndAtParameterName(env: NodeJS.ProcessEnv = process.env): string {
  const name = env.ROLUST_TRIAL_END_AT_PARAMETER?.trim();
  if (!name) {
    throw new ConfigurationError(
      "環境変数 ROLUST_TRIAL_END_AT_PARAMETER が設定されていません（試用期限を置く SSM パラメータ名）",
    );
  }
  return name;
}

export function isTrialEnabled(env: NodeJS.ProcessEnv = process.env): boolean {
  const value = env.ROLUST_TRIAL_ENABLED?.trim();
  if (value === undefined || value === "false") return false;
  if (value === "true") return true;
  throw new ConfigurationError(
    "環境変数 ROLUST_TRIAL_ENABLED は true または false でなければなりません",
  );
}

export function parseTrialEndAt(value: string): Date {
  const trimmed = value.trim();
  if (!UTC_ISO.test(trimmed)) {
    throw new TrialUnavailableError(null);
  }

  const date = new Date(trimmed);
  if (Number.isNaN(date.getTime())) {
    throw new TrialUnavailableError(null);
  }
  return date;
}

let client: SSMClient | null = null;

function getClient(env: NodeJS.ProcessEnv): SSMClient {
  if (client) return client;
  const region = env.AWS_REGION?.trim();
  client = new SSMClient(region ? { region } : {});
  return client;
}

export async function loadTrialEndAt(env: NodeJS.ProcessEnv = process.env): Promise<Date> {
  const name = loadTrialEndAtParameterName(env);
  try {
    const response = await getClient(env).send(new GetParameterCommand({ Name: name }));
    const value = response.Parameter?.Value;
    if (!value) throw new TrialUnavailableError(null);
    return parseTrialEndAt(value);
  } catch (error) {
    if (error instanceof TrialUnavailableError) throw error;
    throw new TrialUnavailableError(awsErrorDetail(error), error);
  }
}

export async function assertConfiguredTrialActive(
  env: NodeJS.ProcessEnv = process.env,
  now: Date = new Date(),
): Promise<void> {
  if (!isTrialEnabled(env)) return;
  assertTrialActive(now, await loadTrialEndAt(env));
}

export function assertTrialActive(now: Date, trialEndAt: Date): void {
  if (now.getTime() >= trialEndAt.getTime()) {
    throw new TrialExpiredError();
  }
}
