import {
  boolean,
  date,
  index,
  integer,
  pgTable,
  real,
  text,
  timestamp,
  unique,
  uuid,
} from "drizzle-orm/pg-core";

const id = () => uuid("id").primaryKey().defaultRandom();
const created = () => timestamp("created_at", { withTimezone: true }).notNull().defaultNow();

export const users = pgTable("users", {
  id: id(),
  email: text("email").notNull().unique(),
  passwordHash: text("password_hash").notNull(),
  name: text("name").notNull(),
  title: text("title"),
  accountType: text("account_type").notNull().default("creator"), // creator | agency | client
  avatarFileId: uuid("avatar_file_id"),
  onboarded: boolean("onboarded").notNull().default(false),
  isDemo: boolean("is_demo").notNull().default(false),
  createdAt: created(),
});

export const sessions = pgTable("sessions", {
  id: text("id").primaryKey(), // sha256 of the cookie token
  userId: uuid("user_id").notNull().references(() => users.id, { onDelete: "cascade" }),
  expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
  createdAt: created(),
});

export const passwordResets = pgTable("password_resets", {
  id: id(),
  userId: uuid("user_id").notNull().references(() => users.id, { onDelete: "cascade" }),
  tokenHash: text("token_hash").notNull().unique(),
  expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
  usedAt: timestamp("used_at", { withTimezone: true }),
  createdAt: created(),
});

export const workspaces = pgTable("workspaces", {
  id: id(),
  name: text("name").notNull(),
  ownerId: uuid("owner_id").notNull().references(() => users.id),
  logoFileId: uuid("logo_file_id"),
  isDemo: boolean("is_demo").notNull().default(false),
  createdAt: created(),
});

export const workspaceMembers = pgTable(
  "workspace_members",
  {
    id: id(),
    workspaceId: uuid("workspace_id").notNull().references(() => workspaces.id, { onDelete: "cascade" }),
    userId: uuid("user_id").notNull().references(() => users.id, { onDelete: "cascade" }),
    role: text("role").notNull(), // owner | admin | creator | client
    createdAt: created(),
  },
  (t) => [unique().on(t.workspaceId, t.userId), index("wm_user_idx").on(t.userId)],
);

export const workspaceSettings = pgTable("workspace_settings", {
  workspaceId: uuid("workspace_id").primaryKey().references(() => workspaces.id, { onDelete: "cascade" }),
  defaultCategory: text("default_category").notNull().default("Web design"),
  deadlineWarningDays: integer("deadline_warning_days").notNull().default(7),
});

export const userPreferences = pgTable("user_preferences", {
  userId: uuid("user_id").primaryKey().references(() => users.id, { onDelete: "cascade" }),
  projectView: text("project_view").notNull().default("grid"),
  projectSort: text("project_sort").notNull().default("updated"),
});

export const projects = pgTable(
  "projects",
  {
    id: id(),
    workspaceId: uuid("workspace_id").notNull().references(() => workspaces.id, { onDelete: "cascade" }),
    name: text("name").notNull(),
    description: text("description").notNull().default(""),
    clientId: uuid("client_id").references(() => users.id, { onDelete: "set null" }),
    clientName: text("client_name"), // contact name for invited clients who have not joined yet
    clientEmail: text("client_email"),
    category: text("category").notNull().default("Web design"),
    status: text("status").notNull().default("planning"),
    previousStatus: text("previous_status"),
    progress: integer("progress").notNull().default(0),
    startDate: date("start_date"),
    dueDate: date("due_date"),
    thumbnailFileId: uuid("thumbnail_file_id"),
    isDemo: boolean("is_demo").notNull().default(false),
    createdBy: uuid("created_by").notNull().references(() => users.id),
    createdAt: created(),
    updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
    completedAt: timestamp("completed_at", { withTimezone: true }),
  },
  (t) => [index("projects_ws_idx").on(t.workspaceId)],
);

export const projectMembers = pgTable(
  "project_members",
  {
    id: id(),
    projectId: uuid("project_id").notNull().references(() => projects.id, { onDelete: "cascade" }),
    userId: uuid("user_id").notNull().references(() => users.id, { onDelete: "cascade" }),
    role: text("role").notNull(), // creator | client
    createdAt: created(),
  },
  (t) => [unique().on(t.projectId, t.userId), index("pm_user_idx").on(t.userId)],
);

export const files = pgTable(
  "files",
  {
    id: id(),
    projectId: uuid("project_id").references(() => projects.id, { onDelete: "cascade" }),
    kind: text("kind").notNull(), // preview | asset | thumbnail | avatar | logo
    name: text("name").notNull(),
    mime: text("mime").notNull(),
    size: integer("size").notNull(),
    storageKey: text("storage_key").notNull(), // "seed:*" keys are rendered on demand for demo content
    uploadedBy: uuid("uploaded_by").references(() => users.id, { onDelete: "set null" }),
    sharedWithClient: boolean("shared_with_client").notNull().default(false),
    isDemo: boolean("is_demo").notNull().default(false),
    createdAt: created(),
  },
  (t) => [index("files_project_idx").on(t.projectId)],
);

export const revisions = pgTable(
  "revisions",
  {
    id: id(),
    projectId: uuid("project_id").notNull().references(() => projects.id, { onDelete: "cascade" }),
    version: integer("version").notNull(),
    title: text("title").notNull(),
    notes: text("notes").notNull().default(""),
    fileId: uuid("file_id").notNull().references(() => files.id),
    uploadedBy: uuid("uploaded_by").notNull().references(() => users.id),
    status: text("status").notNull().default("shared"), // shared | in_review | changes_requested | approved | superseded
    createdAt: created(),
  },
  (t) => [unique().on(t.projectId, t.version)],
);

export const comments = pgTable(
  "comments",
  {
    id: id(),
    projectId: uuid("project_id").notNull().references(() => projects.id, { onDelete: "cascade" }),
    revisionId: uuid("revision_id").notNull().references(() => revisions.id, { onDelete: "cascade" }),
    number: integer("number").notNull(),
    authorId: uuid("author_id").notNull().references(() => users.id, { onDelete: "cascade" }),
    body: text("body").notNull(),
    x: real("x").notNull(), // percent of preview width (0-100)
    y: real("y").notNull(), // percent of preview height (0-100)
    status: text("status").notNull().default("open"), // open | resolved
    resolvedBy: uuid("resolved_by").references(() => users.id, { onDelete: "set null" }),
    resolvedAt: timestamp("resolved_at", { withTimezone: true }),
    editedAt: timestamp("edited_at", { withTimezone: true }),
    createdAt: created(),
  },
  (t) => [index("comments_project_idx").on(t.projectId), index("comments_rev_idx").on(t.revisionId)],
);

export const replies = pgTable("replies", {
  id: id(),
  commentId: uuid("comment_id").notNull().references(() => comments.id, { onDelete: "cascade" }),
  authorId: uuid("author_id").notNull().references(() => users.id, { onDelete: "cascade" }),
  body: text("body").notNull(),
  createdAt: created(),
});

export const approvalRequests = pgTable("approval_requests", {
  id: id(),
  projectId: uuid("project_id").notNull().references(() => projects.id, { onDelete: "cascade" }),
  revisionId: uuid("revision_id").notNull().references(() => revisions.id, { onDelete: "cascade" }),
  requestedBy: uuid("requested_by").notNull().references(() => users.id),
  message: text("message").notNull().default(""),
  status: text("status").notNull().default("pending"), // pending | approved | changes_requested | cancelled
  createdAt: created(),
  respondedAt: timestamp("responded_at", { withTimezone: true }),
});

export const approvalRecords = pgTable("approval_records", {
  id: id(),
  requestId: uuid("request_id").references(() => approvalRequests.id, { onDelete: "set null" }),
  projectId: uuid("project_id").notNull().references(() => projects.id, { onDelete: "cascade" }),
  revisionId: uuid("revision_id").notNull().references(() => revisions.id, { onDelete: "cascade" }),
  userId: uuid("user_id").notNull().references(() => users.id),
  decision: text("decision").notNull(), // approved | changes_requested
  note: text("note").notNull().default(""),
  createdAt: created(),
});

export const notifications = pgTable(
  "notifications",
  {
    id: id(),
    userId: uuid("user_id").notNull().references(() => users.id, { onDelete: "cascade" }),
    projectId: uuid("project_id").references(() => projects.id, { onDelete: "cascade" }),
    type: text("type").notNull(),
    title: text("title").notNull(),
    body: text("body").notNull().default(""),
    tab: text("tab"),
    commentId: uuid("comment_id"),
    readAt: timestamp("read_at", { withTimezone: true }),
    createdAt: created(),
  },
  (t) => [index("notif_user_idx").on(t.userId)],
);

export const activityEvents = pgTable(
  "activity_events",
  {
    id: id(),
    projectId: uuid("project_id").notNull().references(() => projects.id, { onDelete: "cascade" }),
    userId: uuid("user_id").references(() => users.id, { onDelete: "set null" }),
    type: text("type").notNull(),
    message: text("message").notNull(),
    relatedId: uuid("related_id"),
    createdAt: created(),
  },
  (t) => [index("activity_project_idx").on(t.projectId)],
);

export const invitations = pgTable("invitations", {
  id: id(),
  workspaceId: uuid("workspace_id").notNull().references(() => workspaces.id, { onDelete: "cascade" }),
  projectId: uuid("project_id").references(() => projects.id, { onDelete: "cascade" }),
  email: text("email").notNull(),
  name: text("name"),
  role: text("role").notNull(), // admin | creator | client
  invitedBy: uuid("invited_by").notNull().references(() => users.id),
  acceptedAt: timestamp("accepted_at", { withTimezone: true }),
  createdAt: created(),
});
