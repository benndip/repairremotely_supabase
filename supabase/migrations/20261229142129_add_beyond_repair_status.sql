-- Terminal outcome when a device cannot be repaired.
-- Added in its own migration so later files can use the new enum value.

alter type public.repair_status add value if not exists 'beyond_repair';
