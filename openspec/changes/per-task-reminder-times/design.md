# Design

Use the task's Google Tasks date and the Mac's local time. Take the first valid standalone 24-hour `HH:mm` tag from the title, then look in the notes if the title has no valid tag. Use the existing 09:00 and 20:00 fallback for tasks without a tag.

Evaluate eligibility on the existing 30-second reminder loop. Refresh Google Tasks once per minute while signed in, and evaluate successful background refreshes immediately. The refresh runs separately so a slow request does not block reminders for tasks already loaded. A task first observed after its tagged time on the scheduled date is eligible at the next check.

Track initial delivery per account session, list, task, date, and time so repeated checks do not repeat the same reminder. Distinguish tasks across lists and include all titles in a shared notification when several tasks are due. Reuse the delivery preference in Settings.
