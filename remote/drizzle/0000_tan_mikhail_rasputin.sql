CREATE TABLE `shelves` (
	`owner` text NOT NULL,
	`shelf` text NOT NULL,
	`revision` integer NOT NULL,
	`payload` text NOT NULL,
	`updated` integer NOT NULL,
	PRIMARY KEY(`owner`, `shelf`)
);
--> statement-breakpoint
CREATE INDEX `shelves_recent` ON `shelves` (`owner`,`updated`);