# Gapino personal blocking and room roles: authorization contract

Status: design-only. No database schema, migration, endpoint, or production behavior is changed by this document. Database changes remain frozen until explicitly authorized.

## Existing limitations

- The users.is_blocked field represents global account suspension/moderation, not a user's personal block list.
- There is no user_blocks relationship in the current schema.
- Rooms are public and have a creator field, but there is no room_members relation, role model, invitation flow, or private-room authorization.
- Never simulate personal blocking by hiding a person in the client or by setting the global suspension flag.

## Personal block model (proposed)

A future user_blocks relation should contain:
- blocker_user_id;
- blocked_user_id;
- created_at;
- unique pair constraint;
- foreign keys to users with deliberate deletion behavior;
- check preventing self-block.

The relation is directional: A blocking B does not silently create a reciprocal block record. Authorization checks should apply the product's documented bilateral interaction policy consistently.

## Personal block API (proposed)

- POST /v1/users/{user_id}/block — create a block for the authenticated user.
- DELETE /v1/users/{user_id}/block — remove only the authenticated user's block.
- GET /v1/me/blocks?limit=&cursor= — list the authenticated user's blocked accounts with minimal public fields.

All routes require a validated session, strict target ID validation, self-block rejection, idempotent create/delete behavior, bounded pagination, and rate limits. The server derives blocker identity from the token; clients cannot submit blocker_user_id.

## Block enforcement matrix

| Operation | Required server decision |
|---|---|
| Create private conversation | Reject if either account blocks the other |
| Send private message | Re-check block state at send time; reject delivery if blocked |
| Read private conversation | Apply block policy consistently; do not leak new content after block |
| Contact discovery | Suppress matches when either direction blocks the other |
| Profile lookup | Hide or minimize profile according to documented block policy |
| Follow / follow request | Reject and remove or neutralize incompatible pending relationship |
| Story feed / detail / view | Do not expose content or record views across a block |
| Room invite / join | Enforce block and room policy before creating membership |
| Report / moderation | Preserve safe reporting access without exposing blocked user's private content |

The precise product behavior for existing conversation history after a block must be explicitly decided. A block should not silently delete either user's records or moderation evidence.

## Room membership and roles (proposed)

A future room_members relation should include:
- room_id and user_id with unique pair;
- role enum: owner, moderator, member;
- membership state: invited, active, removed, or left;
- invited_by and joined_at timestamps where applicable;
- audit metadata for role changes and removals.

A room must have exactly one active owner. Ownership transfer must be atomic and audited. Removing or suspending an owner must not leave an ownerless room; define a succession flow before implementation.

### Role capabilities

| Capability | Owner | Moderator | Member |
|---|---:|---:|---:|
| Read active room | Yes | Yes | Yes |
| Send messages | Yes | Yes | Yes |
| Invite members | Yes | Configurable | No |
| Remove ordinary members | Yes | Configurable | No |
| Moderate room messages | Yes | Yes | No |
| Change room settings | Yes | Limited | No |
| Assign moderators | Yes | No | No |
| Transfer ownership | Yes | No | No |
| Delete/close room | Yes | No | No |

### Room authorization rules

- Public visibility does not imply permission to administer a room.
- Every read/write operation must verify room visibility and membership/role where applicable.
- The creator is not automatically a permanent owner unless the server creates and protects the corresponding owner membership in the same transaction.
- Invitation tokens must be random, single-use or bounded-use, expiring, revocable, and scoped to one room and role ceiling.
- A moderator cannot promote another moderator or transfer ownership.
- Removed or banned members cannot continue using stale client state or cached credentials to write.
- Message moderation and member removal must be audited and reportable.
- Public room discovery may remain available without membership, but sending messages should follow a documented policy (active member required or explicitly public posting).

## Required transactional guarantees

- Create room and initial owner membership atomically.
- Transfer ownership atomically with exactly-one-owner invariant.
- Accept invitation atomically with invitation state transition and membership uniqueness.
- Remove member and revoke active invitations in a consistent transaction.
- Serialize concurrent role changes to prevent privilege escalation and duplicate ownership.

## Rollout sequence

1. Approve policy decisions for block behavior, public posting, owner succession, and moderator permissions.
2. Review schema and migration/rollback plan; this document does not authorize any migration.
3. Add server authorization checks before exposing UI controls.
4. Add audited admin/moderator actions and report integration.
5. Implement typed API methods and account/room scoped client state.
6. Migrate existing rooms carefully, assigning creator ownership only where source data is trustworthy.
7. Enable gradually after security review and an explicitly authorized test/release phase.

## Acceptance criteria

- [ ] Personal blocks are distinct from global account suspension.
- [ ] Every relevant endpoint enforces the same block policy server-side.
- [ ] Blocked state is account-scoped and cleared safely on logout/account switch.
- [ ] Rooms have one active owner and constrained role transitions.
- [ ] All membership and role writes are transactional and audited.
- [ ] Public visibility, membership, posting, and moderation permissions are separate concepts.
- [ ] Stale clients cannot bypass revoked membership or blocks.
- [ ] Existing history and evidence retention rules are documented.
- [ ] Migration, security review, tests, and rollout occur only after separate explicit approval.
