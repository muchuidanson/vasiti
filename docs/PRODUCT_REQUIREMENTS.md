# Product Requirements

This document records only requirements confirmed by the product owner.
Anything not confirmed is listed under **Open questions** rather than assumed.

## Confirmed feature areas

### Home
- Social feed.
- Posts, including photos and videos.
- Anonymous posting.

### Around You
- Campus discovery.
- Live status pins.
- Nearby activity.

### Pods
- Student communities.
- Group conversations.

### Me
- Profiles.
- Badges.
- Student identity.

### Supporting capabilities (implied by the feature areas; folders reserved)
- Authentication (`features/auth`).
- Posts and comments (`features/posts`, `features/comments`).
- Notifications (`features/notifications`).

## Non-functional requirements (confirmed)
- Built with the locked stack (see `DECISIONS.md`).
- No secrets in the client; Supabase service-role key never in Flutter.
- Row Level Security on all user data tables.
- App must run without Supabase credentials during early development.

## Open questions (need product owner input)
1. Sign-in methods (email, phone, Google/Apple, university SSO)?
2. How is "student identity" verified (e.g. `.edu`/university email, ID upload)?
3. Anonymous posting: anonymous to other users only, or also to moderators/admins?
4. Moderation and reporting requirements for posts, comments and Pods.
5. Location: precision, consent, retention and visibility rules for Around You.
6. Live status pins: what statuses exist and how long do they last?
7. Badges: what earns a badge and who issues them?
8. Pods: public vs private, roles, size limits, invitation model.
9. Media limits (video length, file size) and storage budget.
10. Target platforms for launch (Android, iOS, web) and launch campuses.
11. Notification types and channels (push, in-app).
