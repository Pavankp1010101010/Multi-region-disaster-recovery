# 0003 — DNS/Traffic Failover Approach

## Status
Accepted

## Context

Once the recovery region is verified healthy, traffic must be redirected from the primary region to the recovery region. Options considered: fully automated Route 53 health-check failover, a manual/operator-triggered DNS change, or a simulated-only approach without a real public domain.

## Decision

For the isolated controlled exercise, use an **operator-directed switch
between private application services through Kubernetes port-forwards**.
The existing public endpoints remain attached to the existing databases and
are not switched for this exercise. Port-forwards traverse the Kubernetes API;
they do not verify the public application endpoints, load balancer routing, a
stable client hostname, DNS failover, or resolver caching. The operator must
first freeze writes, declare the exercise and verify the recovery region
before directing test traffic there.

An eventual real DNS implementation requires an operator-controlled domain,
a delegated hosted zone and a separately designed traffic policy. Route 53
failover routing is a candidate, but it is not implemented or demonstrated by
the endpoint exercise. In particular, health-check-driven automatic routing
can send traffic to a read-only replica or automatically return traffic to a
stale primary; an actual design must gate routing on writable recovery and
prevent unsafe automatic failback.

## Consequences

- The private exercise can measure its operator-directed recovery path, but
  not public endpoint recovery, real DNS failover, or client/resolver caching.
  Those checkpoints remain unverified until separately exercised.
- Readers can adapt the project to their own domain, but no domain or hosted
  zone is provided by this project.
- External readiness checks monitor endpoints; they do not themselves switch
  traffic or establish that a database is writable.
