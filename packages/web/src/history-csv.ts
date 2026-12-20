import type { ChangeRequest, Locale } from "@rolust/core";

import { localizeMessage } from "./i18n/describe.js";
import type { Messages } from "./i18n/messages/ja.js";
import { actorLabel, kindLabel, statusLabel } from "./labels.js";

function csvCell(value: string, protectFormula = true): string {
  const safeValue = protectFormula && /^\s*[=+\-@]/u.test(value) ? `'${value}` : value;
  const escaped = safeValue.replaceAll('"', '""');
  return /[",\r\n]/u.test(safeValue) ? `"${escaped}"` : escaped;
}

function localDateTimeFormatter(timeZone: string): { format: (date: Date) => string } {
  const formatter = new Intl.DateTimeFormat("en-US-u-ca-gregory-nu-latn", {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    timeZone,
    timeZoneName: "longOffset",
    hourCycle: "h23",
  });
  return {
    format(date) {
      const parts = formatter.formatToParts(date);
      const part = (type: Intl.DateTimeFormatPartTypes): string => {
        const value = parts.find((p) => p.type === type)?.value;
        if (value === undefined) throw new Error(`Missing date/time part: ${type}`);
        return value;
      };
      const zone = part("timeZoneName");
      const offset = zone === "GMT" ? "+00:00" : /^GMT([+-]\d{2}:\d{2})$/u.exec(zone)?.[1];
      if (!offset) throw new Error(`Unexpected time zone offset: ${zone}`);
      return (
        `${part("year")}-${part("month")}-${part("day")}T` +
        `${part("hour")}:${part("minute")}:${part("second")}${offset}`
      );
    },
  };
}

export function buildHistoryCsv(
  requests: readonly ChangeRequest[],
  messages: Messages,
  appLocale: Locale,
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
  const localDateTime = localDateTimeFormatter(timeZone);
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
