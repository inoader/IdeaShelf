import { sqliteTable, integer, text, primaryKey, index } from "drizzle-orm/sqlite-core";

export const shelves = sqliteTable("shelves", {
  owner: text("owner").notNull(),
  shelf: text("shelf").notNull(),
  revision: integer("revision").notNull(),
  payload: text("payload").notNull(),
  updated: integer("updated").notNull(),
}, t => [primaryKey({columns:[t.owner,t.shelf]}),index("shelves_recent").on(t.owner,t.updated)]);
