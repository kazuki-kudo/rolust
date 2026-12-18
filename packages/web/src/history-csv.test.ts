import type { ChangeRequest } from "@rolust/core";
import { describe, expect, it } from "vitest";

import { en } from "./i18n/messages/en.js";
import { ja } from "./i18n/messages/ja.js";
import { buildHistoryCsv } from "./history-csv.js";

const headersJa = [
  "申請 ID",
  "状態",
  "種別",
  "対象ロール ARN",
  "作成日時 UTC",
  "作成日時 ローカル",
  "反映日時 UTC",
  "反映日時 ローカル",
  "作成者",
  "反映者",
  "追加 ARN 配列",
  "削除 ARN 配列",
  "反映結果",
  "エラーコード",
  "結果メッセージ",
];

const baseRequest: ChangeRequest = {
  changeRequestId: "cr-full-0001",
  poolId: "private-pool-id",
  roleArn: "arn:aws:iam::111122223333:role/DeployProd",
  addUserArns: [
    "arn:aws:iam::111122223333:user/alice",
    "arn:aws:iam::111122223333:user/bob",
  ],
  removeUserArns: ["arn:aws:iam::111122223333:user/old"],
  status: "failed",
  kind: "restore",
  createdAt: "2026-07-31T10:04:00.000Z",
  createdBy: { name: "creator", sub: "private-creator-sub" },
  appliedAt: "2026-07-31T11:04:00.000Z",
  appliedBy: { name: "applier", sub: "private-applier-sub" },
  result: {
    ok: false,
    errorCode: "AccessDenied",
    message: "Could not apply the request",
  },
};

function requestWith(overrides: Partial<ChangeRequest>): ChangeRequest {
  return { ...baseRequest, ...overrides };
}

describe("buildHistoryCsv", () => {
  it("writes full request details with UTC and browser-local timestamps", () => {
    const csv = buildHistoryCsv([baseRequest], ja, "ja", "en-GB", "Asia/Tokyo");
    const localCreatedAt = new Intl.DateTimeFormat("en-GB", {
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      second: "2-digit",
      timeZone: "Asia/Tokyo",
      timeZoneName: "shortOffset",
      hourCycle: "h23",
    }).format(new Date(baseRequest.createdAt));

    expect(csv.startsWith("\uFEFF")).toBe(true);
    expect(csv.slice(1).split("\r\n")).toHaveLength(3);
    expect(csv.slice(1).split("\r\n")[0]).toBe(headersJa.join(","));
    expect(csv).toContain(baseRequest.changeRequestId);
    expect(csv).toContain(baseRequest.roleArn);
    expect(csv).toContain("失敗");
    expect(csv).toContain(ja.kind.restore);
    expect(csv).toContain(baseRequest.createdAt);
    expect(csv).toContain(baseRequest.appliedAt!);
    expect(localCreatedAt).toContain("GMT+9");
    expect(csv).toContain(`"${localCreatedAt}"`);
    expect(csv).toContain("creator");
    expect(csv).toContain("applier");
    expect(csv).toContain('""arn:aws:iam::111122223333:user/alice""');
    expect(csv).toContain("AccessDenied");
    expect(csv).toContain("Could not apply the request");
    expect(csv).not.toContain(baseRequest.poolId);
    expect(csv).not.toContain("private-creator-sub");
    expect(csv).not.toContain("private-applier-sub");
  });

  it("writes a header-only file for no requests and leaves null result fields blank", () => {
    const emptyCsv = buildHistoryCsv([], ja, "ja", "ja-JP", "Asia/Tokyo");
    expect(emptyCsv).toBe(`\uFEFF${headersJa.join(",")}\r\n`);

    const request = requestWith({
      changeRequestId: "cr-draft-empty",
      addUserArns: [],
      removeUserArns: [],
      status: "draft",
      kind: undefined,
      createdBy: null,
      appliedAt: null,
      appliedBy: null,
      result: null,
    });
    const csv = buildHistoryCsv([request], ja, "ja", "en-GB", "Asia/Tokyo");

    expect(csv).toContain(",—,—,[],[],,,\r\n");
    expect(csv).not.toContain("AccessDenied");
  });

  it("quotes CSV delimiters and neutralizes formula-like text", () => {
    const request = requestWith({
      changeRequestId: "=1",
      roleArn: "+role",
      createdBy: { name: " -creator", sub: "private-sub" },
      appliedBy: { name: "@applier", sub: "private-sub" },
      result: {
        ok: false,
        errorCode: "AccessDenied",
        message: 'line 1, "quoted"\r\nline 2',
      },
    });
    const csv = buildHistoryCsv([request], ja, "ja", "en-GB", "Asia/Tokyo");

    expect(csv).toContain("\r\n'=1,");
    expect(csv).toContain(",'+role,");
    expect(csv).toContain(",' -creator,'@applier,");
    expect(csv).toContain('"line 1, ""quoted""\r\nline 2"');
  });

  it("uses the selected application language for headers, status, kind, and result labels", () => {
    const request = requestWith({
      status: "applied",
      kind: "adopt",
      result: { ok: true, errorCode: null, message: "Succeeded" },
    });
    const csv = buildHistoryCsv([request], en, "en", "en-US", "UTC");

    expect(csv).toContain("Request ID,Status,Kind,IAM role ARN");
    expect(csv).toContain("Applied");
    expect(csv).toContain(en.kind.adopt);
    expect(csv).toContain("Succeeded");
  });

  it("writes local timestamps in ASCII only when the application language is English, whatever the browser locale (Issue #293)", () => {
    const csv = buildHistoryCsv([baseRequest], en, "en", "ja-JP", "Asia/Tokyo");

    expect(csv).toContain(",2026-07-31 19:04:00 GMT+9,");
    expect(csv).toContain(",2026-07-31 20:04:00 GMT+9,");
    // eslint-disable-next-line no-control-regex
    expect(csv.slice(1)).toMatch(/^[\x00-\x7F]*$/u);
  });

  it("keeps the browser locale for local timestamps when the application language is Japanese", () => {
    const csv = buildHistoryCsv([baseRequest], ja, "ja", "ja-JP", "Asia/Tokyo");

    expect(csv).toContain("2026/07/31 19時04分00秒 GMT+9");
  });
});
