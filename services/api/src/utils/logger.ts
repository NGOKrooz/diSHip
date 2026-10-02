/* Minimal logger wrapper so we have a single place to swap in a real logging
 * library (pino/winston) later without touching call sites. */

type LogFields = Record<string, unknown>;

function format(level: string, message: string, fields?: LogFields): string {
  const timestamp = new Date().toISOString();
  const extra = fields ? ` ${JSON.stringify(fields)}` : "";
  return `[${timestamp}] [${level}] ${message}${extra}`;
}

export const logger = {
  info(message: string, fields?: LogFields): void {
    console.log(format("INFO", message, fields));
  },
  warn(message: string, fields?: LogFields): void {
    console.warn(format("WARN", message, fields));
  },
  error(message: string, fields?: LogFields): void {
    console.error(format("ERROR", message, fields));
  },
};
