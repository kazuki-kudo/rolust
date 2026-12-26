import { GetParameterCommand, SSMClient } from "@aws-sdk/client-ssm";
import { mockClient } from "aws-sdk-client-mock";
import { beforeEach, describe, expect, it } from "vitest";

import { ConfigurationError } from "./errors.js";
import {
  TrialExpiredError,
  TrialUnavailableError,
  assertTrialActive,
  loadTrialEndAt,
  parseTrialEndAt,
} from "./trial-expiry.js";

const ssmMock = mockClient(SSMClient);
const NAME = "/rolust/trial/end-at";
const ENV = {
  AWS_REGION: "ap-northeast-1",
  ROLUST_TRIAL_END_AT_PARAMETER: NAME,
} as NodeJS.ProcessEnv;

beforeEach(() => {
  ssmMock.reset();
});

describe("loadTrialEndAt", () => {
  it("SSM の UTC 時刻を Date として読む", async () => {
    ssmMock.on(GetParameterCommand).resolves({ Parameter: { Value: "2026-12-24T09:00:00Z" } });

    await expect(loadTrialEndAt(ENV)).resolves.toEqual(new Date("2026-12-24T09:00:00Z"));
    expect(ssmMock.commandCalls(GetParameterCommand)[0]?.args[0].input).toEqual({ Name: NAME });
  });

  it("パラメータ名が無ければ ConfigurationError", async () => {
    await expect(loadTrialEndAt({ AWS_REGION: ENV.AWS_REGION })).rejects.toBeInstanceOf(ConfigurationError);
  });

  it("SSM が読めなければ TrialUnavailableError", async () => {
    ssmMock.on(GetParameterCommand).rejects(Object.assign(new Error("denied"), { name: "AccessDeniedException" }));

    await expect(loadTrialEndAt(ENV)).rejects.toBeInstanceOf(TrialUnavailableError);
  });

  it("空または不正な期限は TrialUnavailableError", async () => {
    ssmMock.on(GetParameterCommand).resolves({ Parameter: { Value: "not-a-date" } });

    await expect(loadTrialEndAt(ENV)).rejects.toBeInstanceOf(TrialUnavailableError);
  });
});

describe("parseTrialEndAt", () => {
  it("ISO 8601 UTC の値を受け入れる", () => {
    expect(parseTrialEndAt("2026-12-24T09:00:00Z")).toEqual(new Date("2026-12-24T09:00:00Z"));
  });

  it.each(["", "2026-12-24", "2026-12-24T09:00:00", "invalid"])(
    "UTC の完全な日時でない値「%s」を拒否する",
    (value) => {
      expect(() => parseTrialEndAt(value)).toThrow(TrialUnavailableError);
    },
  );
});

describe("assertTrialActive", () => {
  const endAt = new Date("2026-12-24T09:00:00Z");

  it("期限前は通過する", () => {
    expect(() => assertTrialActive(new Date("2026-12-24T08:59:59Z"), endAt)).not.toThrow();
  });

  it("期限と同時刻は期限切れとして拒否する", () => {
    expect(() => assertTrialActive(endAt, endAt)).toThrow(TrialExpiredError);
  });

  it("期限後は期限切れとして拒否する", () => {
    expect(() => assertTrialActive(new Date("2026-12-24T09:00:01Z"), endAt)).toThrow(TrialExpiredError);
  });
});
