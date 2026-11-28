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

### Authentication (confirmed, Milestone 03)
- Email one-time code; any valid email address may register.
- Launch audience: multiple universities; institution email domains are configurable.
- A matching institutional email is shown as such; it does not establish
  verified-student status. A personal email never does.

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
1. ~~Sign-in methods~~ — decided: email OTP only (Milestone 03, D-022).
2. Student identity: institutional email domains are recorded (D-023, D-024);
   how enrolment itself is verified is still open.
3. Anonymous posting: anonymous to other users only, or also to moderators/admins?
4. Moderation and reporting requirements for posts, comments and Pods.
5. Location: precision, consent, retention and visibility rules for Around You.
6. Live status pins: what statuses exist and how long do they last?
7. Badges: what earns a badge and who issues them?
8. Pods: public vs private, roles, size limits, invitation model.
9. Media limits (video length, file size) and storage budget.
10. Target platforms for launch (Android, iOS, web) and launch campuses.
11. Notification types and channels (push, in-app).
