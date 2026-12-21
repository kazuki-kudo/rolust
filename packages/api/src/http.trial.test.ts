import type { APIGatewayProxyEvent } from "aws-lambda";
import { GetParameterCommand, SSMClient } from "@aws-sdk/client-ssm";
import { mockClient } from "aws-sdk-client-mock";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { createHandler, type Route } from "./http.js";

const ssmMock = mockClient(SSMClient);

function event(): APIGatewayProxyEvent {
  return {
    httpMethod: "GET",
    path: "/api/t",
    headers: {},
    multiValueHeaders: {},
    queryStringParameters: null,
    multiValueQueryStringParameters: null,
    pathParameters: null,
    stageVariables: null,
    body: null,
    isBase64Encoded: false,
    resource: "/{proxy+}",
    requestContext: { accountId: "555566667777" } as APIGatewayProxyEvent["requestContext"],
  };
}

const routeHandler = vi.fn(async () => ({ statusCode: 200, body: { ok: true } }));
const handler = createHandler([{ method: "GET", pattern: "/t", requires: "none", handler: routeHandler } satisfies Route]);

beforeEach(() => {
  vi.stubEnv("ROLUST_AUTH_MODE", "basic");
  vi.stubEnv("ROLUST_TRIAL_ENABLED", "true");
  vi.stubEnv("ROLUST_TRIAL_END_AT_PARAMETER", "/rolust/trial/end-at");
  ssmMock.reset();
  routeHandler.mockClear();
});

afterEach(() => {
  vi.unstubAllEnvs();
});

describe("trial expiry at the common HTTP boundary", () => {
  it("期限前は既存のルートへ進む", async () => {
    ssmMock.on(GetParameterCommand).resolves({ Parameter: { Value: "2999-12-31T00:00:00Z" } });

    const response = await handler(event());

    expect(response.statusCode).toBe(200);
    expect(routeHandler).toHaveBeenCalledOnce();
  });

  it("期限切れは 403 TrialExpired で、ルートハンドラを呼ばない", async () => {
    ssmMock.on(GetParameterCommand).resolves({ Parameter: { Value: "2000-01-01T00:00:00Z" } });

    const response = await handler(event());

    expect(response.statusCode).toBe(403);
    expect(JSON.parse(response.body)).toMatchObject({ code: "TrialExpired" });
    expect(routeHandler).not.toHaveBeenCalled();
  });

  it("期限を確認できなければ 503 TrialUnavailable で、ルートハンドラを呼ばない", async () => {
    ssmMock.on(GetParameterCommand).rejects(Object.assign(new Error("denied"), { name: "AccessDeniedException" }));

    const response = await handler(event());

    expect(response.statusCode).toBe(503);
    expect(JSON.parse(response.body)).toMatchObject({ code: "TrialUnavailable", retryable: true });
    expect(routeHandler).not.toHaveBeenCalled();
  });

  it("試用モードでなければ既存環境として期限を読まない", async () => {
    vi.stubEnv("ROLUST_TRIAL_ENABLED", "false");

    const response = await handler(event());

    expect(response.statusCode).toBe(200);
    expect(ssmMock.commandCalls(GetParameterCommand)).toHaveLength(0);
  });
});
