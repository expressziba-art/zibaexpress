# Chat polish — 2026-11-21

Buyer and seller share product chat with account/conversation-scoped local drafts for text, attached photos, and completed voice recordings. Failed sends retain their operation ID across screen reopening. Successful sends remove drafts. Closing a voice preview keeps it; Discard removes it. Recording in progress must be stopped to save it. Local drafts do not sync across devices.

Voice playback includes elapsed/total time, seek control, pause/resume and 1x/1.5x/2x speed. Existing push routes open the specific conversation. Buyer inbox now shows an unread count; both apps refresh unread badges when chat marks messages read.

Deploy supabase/migrations/202611210002_chat_read_notifications.sql to clear related unread notifications when all incoming messages in that conversation have been read. Deployment is awaiting user confirmation. Existing push functions do not require redeployment for this change.

Validation: database regression suite, four shared-chat/draft tests and five buyer notification routing tests passed. Buyer and seller debug Android APKs built. Physical-device playback/seek and process-restart checks remain to be done.
