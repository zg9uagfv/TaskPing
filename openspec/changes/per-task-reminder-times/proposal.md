# Remind each task at its scheduled time

TaskPing currently runs reminders at 09:00 and 20:00. An incomplete task scheduled at 09:30 needs a reminder when 09:30 arrives, regardless of those defaults. Every task due at the same time needs to be represented in the reminder.

Google Tasks exposes the scheduled date through its public API. The proposed source for the local reminder time is a 24-hour `HH:mm` tag in the task title or notes. The existing reminder settings and fallback times continue to apply to tasks without a valid tag.
