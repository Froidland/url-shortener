CREATE TYPE "user_role" AS ENUM('user', 'trusted', 'admin');--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "role" "user_role" DEFAULT 'user'::"user_role" NOT NULL;--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "is_banned" boolean DEFAULT false NOT NULL;--> statement-breakpoint
UPDATE "users" SET "role" = 'trusted' WHERE "is_allowed_custom_slugs";