import type { ChangeRequest, Locale } from "@rolust/core";

import { localizeMessage } from "./i18n/describe.js";
import type { Messages } from "./i18n/messages/ja.js";
import { actorLabel, kindLabel, statusLabel } from "./labels.js";

function csvCell(value: string, protectFormula = true): string {
  const safeValue = protectFormula && /^\s*[=+\-@]/u.test(value) ? `'${value}` : value;
  const escaped = safeValue.replaceAll('"', '""');
  return /[",\r\n]/u.test(safeValue) ? `"${escaped}"` : escaped;
}

export function buildHistoryCsv(
  requests: readonly ChangeRequest[],
  messages: Messages,
  appLocale: Locale,
  browserLocale: string,
  timeZone: string,
): string {
  const headers = messages.history.csvHeaders;
  const headerRow = [
    headers.requestId,
    headers.status,
    headers.kind,
    headers.roleArn,
    headers.createdAtUtc,
    headers.createdAtLocal,
    headers.appliedAtUtc,
    headers.appliedAtLocal,
    headers.createdBy,
    headers.appliedBy,
    headers.addUserArns,
    headers.removeUserArns,
    headers.result,
    headers.errorCode,
    headers.resultMessage,
  ]
    .map((value) => csvCell(value, false))
    .join(",");
  const localDateTime = new Intl.DateTimeFormat(browserLocale, {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    timeZone,
    timeZoneName: "shortOffset",
    hourCycle: "h23",
  });
  const rows = requests.map((request) => {
    const result = request.result;
    const values = [
      request.changeRequestId,
      statusLabel(messages, request.status),
      kindLabel(messages, request.kind) ?? "",
      request.roleArn,
      request.createdAt,
      localDateTime.format(new Date(request.createdAt)),
      request.appliedAt ?? "",
      request.appliedAt ? localDateTime.format(new Date(request.appliedAt)) : "",
      actorLabel(request.createdBy),
      actorLabel(request.appliedBy),
      JSON.stringify(request.addUserArns),
      JSON.stringify(request.removeUserArns),
      result
        ? result.ok
          ? messages.history.csvOutcome.success
          : messages.history.csvOutcome.failure
        : "",
      result?.errorCode ?? "",
      result ? localizeMessage(appLocale, result.message, result.localized) : "",
    ];
    return values.map((value) => csvCell(value)).join(",");
  });

  return `\uFEFF${[headerRow, ...rows].join("\r\n")}\r\n`;
}
