// Placeholder for shared domain types (Order, Vendor, MenuItem, etc.)
// These will mirror the Prisma models once the API's domain logic is built out,
// so the admin dashboard and API do not maintain divergent type definitions.

export type OrderStatus =
  | "PENDING"
  | "ACCEPTED"
  | "PREPARING"
  | "READY"
  | "PICKED_UP"
  | "DELIVERED"
  | "CANCELLED";

export type UserRole = "CUSTOMER" | "VENDOR" | "RIDER" | "ADMIN";
