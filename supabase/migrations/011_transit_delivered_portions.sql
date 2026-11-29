-- Migration 011: Per-school delivered portion count on transit_handovers
-- Enables courier drop allocation per school and auto-prefill for school tray return (G05).

alter table public.transit_handovers
  add column if not exists delivered_portions integer
  check (delivered_portions is null or delivered_portions > 0);
