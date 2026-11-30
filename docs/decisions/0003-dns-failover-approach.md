# 0003 — DNS/Traffic Failover Approach

## Status
Accepted

## Context

Once the recovery region is verified healthy, traffic must be redirected from the primary region to the recovery region. Options considered: fully automated Route 53 health-check failover, a manual/operator-triggered DNS change, or a simulated-only approach without a real public domain.

## Decision

For the current controlled exercise, use an **operator-directed switch between
the two regional application endpoints**. This does not provide a stable
client hostname, automatic DNS failover, or evidence about resolver caching.
The operator must first freeze writes, declare the exercise and verify the
recovery region before directing test traffic there.

An eventual real DNS implementation requires an operator-controlled domain,
a delegated hosted zone and a separately designed traffic policy. Route 53
failover routing is a candidate, but it is not implemented or demonstrated by
the endpoint exercise. In particular, health-check-driven automatic routing
can send traffic to a read-only replica or automatically return traffic to a
stale primary; an actual design must gate routing on writable recovery and
prevent unsafe automatic failback.

## Consequences

- The endpoint exercise measures an operator-directed recovery path, **not**
  real DNS failover or client/resolver caching. The original DNS checkpoint
  remains unverified until a separate domain-backed exercise.
- Readers can adapt the project to their own domain, but no domain or hosted
  zone is provided by this project.
- External readiness checks monitor endpoints; they do not themselves switch
  traffic or establish that a database is writable.
