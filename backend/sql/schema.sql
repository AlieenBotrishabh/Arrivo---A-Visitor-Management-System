-- Arrivo - MySQL 8.0 schema (design PDF, Appendix A, plus password_resets, visit_verifications
-- and stored_files). Generated from backend/app/models. The easy way to create everything is:  python -m app.setup_db
-- To run this file by hand instead:  mysql -u root -p < sql/schema.sql

CREATE DATABASE IF NOT EXISTS arrivo DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE arrivo;

CREATE TABLE settings (
	setting_key VARCHAR(60) NOT NULL, 
	setting_value VARCHAR(255) NOT NULL, 
	updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, 
	PRIMARY KEY (setting_key)
) ENGINE=InnoDB;

CREATE TABLE stored_files (
	file_key VARCHAR(60) NOT NULL, 
	content_type VARCHAR(40) NOT NULL, 
	data MEDIUMBLOB NOT NULL, 
	updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, 
	PRIMARY KEY (file_key)
) ENGINE=InnoDB;

CREATE TABLE users (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	full_name VARCHAR(120) NOT NULL, 
	email VARCHAR(190) NOT NULL, 
	phone VARCHAR(20), 
	password_hash VARCHAR(255) NOT NULL, 
	`role` ENUM('ADMIN','RECEPTIONIST','SECURITY','EMPLOYEE','MANAGER') NOT NULL DEFAULT 'EMPLOYEE', 
	department VARCHAR(80), 
	backup_user_id INTEGER UNSIGNED, 
	is_active BOOL NOT NULL DEFAULT 1, 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, 
	PRIMARY KEY (id), 
	UNIQUE (email), 
	CONSTRAINT fk_users_backup FOREIGN KEY(backup_user_id) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE visitors (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	full_name VARCHAR(120) NOT NULL, 
	company VARCHAR(120), 
	email VARCHAR(190), 
	phone VARCHAR(20), 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, 
	PRIMARY KEY (id)
) ENGINE=InnoDB;
CREATE INDEX ix_visitors_email ON visitors (email);
CREATE INDEX ix_visitors_phone ON visitors (phone);

CREATE TABLE password_resets (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	user_id INTEGER UNSIGNED NOT NULL, 
	code_hash CHAR(64) NOT NULL, 
	expires_at DATETIME NOT NULL, 
	attempts INTEGER NOT NULL DEFAULT 0, 
	used_at DATETIME, 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	PRIMARY KEY (id), 
	CONSTRAINT fk_resets_user FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE INDEX ix_resets_user ON password_resets (user_id, used_at);

CREATE TABLE visits (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	visitor_id INTEGER UNSIGNED, 
	host_id INTEGER UNSIGNED NOT NULL, 
	created_by INTEGER UNSIGNED NOT NULL, 
	visit_type ENUM('INVITED','WALK_IN') NOT NULL, 
	purpose VARCHAR(255) NOT NULL, 
	meeting_room VARCHAR(60), 
	expected_arrival DATETIME NOT NULL, 
	status ENUM('INVITED','REGISTERED','PENDING_APPROVAL','APPROVED','REJECTED','CHECKED_IN','ESCALATED','WITH_HOST','CHECKED_OUT','CANCELLED','RESCHEDULED') NOT NULL, 
	invite_email VARCHAR(190), 
	invite_token CHAR(32), 
	qr_token CHAR(32), 
	approved_by INTEGER UNSIGNED, 
	approved_at DATETIME, 
	rejection_reason VARCHAR(255), 
	arrived_at DATETIME, 
	ack_deadline DATETIME, 
	acknowledged_at DATETIME, 
	acknowledged_by INTEGER UNSIGNED, 
	host_met_at DATETIME, 
	checked_out_at DATETIME, 
	rescheduled_from_id INTEGER UNSIGNED, 
	wait_seconds INTEGER GENERATED ALWAYS AS (TIMESTAMPDIFF(SECOND, arrived_at, host_met_at)) STORED, 
	meeting_seconds INTEGER GENERATED ALWAYS AS (TIMESTAMPDIFF(SECOND, host_met_at, checked_out_at)) STORED, 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, 
	PRIMARY KEY (id), 
	CONSTRAINT fk_visits_visitor FOREIGN KEY(visitor_id) REFERENCES visitors (id), 
	CONSTRAINT fk_visits_host FOREIGN KEY(host_id) REFERENCES users (id), 
	CONSTRAINT fk_visits_creator FOREIGN KEY(created_by) REFERENCES users (id), 
	UNIQUE (invite_token), 
	UNIQUE (qr_token), 
	CONSTRAINT fk_visits_approver FOREIGN KEY(approved_by) REFERENCES users (id), 
	CONSTRAINT fk_visits_acker FOREIGN KEY(acknowledged_by) REFERENCES users (id), 
	CONSTRAINT fk_visits_resched FOREIGN KEY(rescheduled_from_id) REFERENCES visits (id)
) ENGINE=InnoDB;
CREATE INDEX ix_visits_deadline ON visits (status, ack_deadline);
CREATE INDEX ix_visits_host ON visits (host_id, expected_arrival);
CREATE INDEX ix_visits_status_arrival ON visits (status, expected_arrival);

CREATE TABLE activity_logs (
	id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, 
	user_id INTEGER UNSIGNED, 
	visit_id INTEGER UNSIGNED, 
	action VARCHAR(60) NOT NULL, 
	details JSON, 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	PRIMARY KEY (id), 
	CONSTRAINT fk_logs_user FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE SET NULL, 
	CONSTRAINT fk_logs_visit FOREIGN KEY(visit_id) REFERENCES visits (id) ON DELETE SET NULL
) ENGINE=InnoDB;
CREATE INDEX ix_logs_visit ON activity_logs (visit_id);

CREATE TABLE escalations (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	visit_id INTEGER UNSIGNED NOT NULL, 
	backup_user_id INTEGER UNSIGNED, 
	alternate_contact VARCHAR(160), 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	resolved_at DATETIME, 
	resolved_by INTEGER UNSIGNED, 
	PRIMARY KEY (id), 
	UNIQUE (visit_id), 
	CONSTRAINT fk_esc_visit FOREIGN KEY(visit_id) REFERENCES visits (id) ON DELETE CASCADE, 
	CONSTRAINT fk_esc_backup FOREIGN KEY(backup_user_id) REFERENCES users (id), 
	CONSTRAINT fk_esc_resolver FOREIGN KEY(resolved_by) REFERENCES users (id)
) ENGINE=InnoDB;

CREATE TABLE host_actions (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	visit_id INTEGER UNSIGNED NOT NULL, 
	user_id INTEGER UNSIGNED NOT NULL, 
	action ENUM('COMING_NOW','SEND_TO_ROOM','DELEGATE','RESCHEDULE') NOT NULL, 
	room VARCHAR(60), 
	delegate_to_id INTEGER UNSIGNED, 
	new_time DATETIME, 
	note VARCHAR(255), 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	PRIMARY KEY (id), 
	CONSTRAINT fk_actions_visit FOREIGN KEY(visit_id) REFERENCES visits (id) ON DELETE CASCADE, 
	CONSTRAINT fk_actions_user FOREIGN KEY(user_id) REFERENCES users (id), 
	CONSTRAINT fk_actions_delegate FOREIGN KEY(delegate_to_id) REFERENCES users (id)
) ENGINE=InnoDB;
CREATE INDEX ix_actions_visit ON host_actions (visit_id);

CREATE TABLE notifications (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	user_id INTEGER UNSIGNED, 
	visit_id INTEGER UNSIGNED, 
	type ENUM('ARRIVAL','APPROVAL_REQUEST','ESCALATION','STATUS') NOT NULL, 
	message VARCHAR(255) NOT NULL, 
	is_read BOOL NOT NULL DEFAULT 0, 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	read_at DATETIME, 
	PRIMARY KEY (id), 
	CONSTRAINT fk_notif_user FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	CONSTRAINT fk_notif_visit FOREIGN KEY(visit_id) REFERENCES visits (id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE INDEX ix_notif_user ON notifications (user_id, is_read);

CREATE TABLE visit_verifications (
	id INTEGER UNSIGNED NOT NULL AUTO_INCREMENT, 
	visit_id INTEGER UNSIGNED NOT NULL, 
	id_type ENUM('AADHAAR','PAN','PASSPORT','DRIVING_LICENCE','VOTER_ID','OTHER') NOT NULL, 
	id_last4 VARCHAR(4) NOT NULL, 
	id_hash CHAR(64) NOT NULL, 
	visitor_photo MEDIUMBLOB NOT NULL, 
	photo_type VARCHAR(20) NOT NULL, 
	id_photo MEDIUMBLOB, 
	id_photo_type VARCHAR(20), 
	verified_by INTEGER UNSIGNED NOT NULL, 
	verified_at DATETIME NOT NULL, 
	created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, 
	PRIMARY KEY (id), 
	UNIQUE (visit_id), 
	CONSTRAINT fk_verifications_visit FOREIGN KEY(visit_id) REFERENCES visits (id) ON DELETE CASCADE, 
	CONSTRAINT fk_verifications_user FOREIGN KEY(verified_by) REFERENCES users (id)
) ENGINE=InnoDB;

-- Default settings (Appendix A seed data).
INSERT INTO settings (setting_key, setting_value) VALUES
  ('ack_timeout_minutes', '5'),
  ('company_name', 'Your Company'),
  ('qr_valid_before_minutes', '60');
