-- Stable IDs make this seed safe to rerun and easy to reference from clients.
insert into master_items (id, name, category, unit, sort_order) values
  ('00000000-0000-4000-8000-000000000001', 'Plastic chair', 'Seating', 'piece', 10),
  ('00000000-0000-4000-8000-000000000002', 'Banquet chair', 'Seating', 'piece', 20),
  ('00000000-0000-4000-8000-000000000003', 'Round table', 'Tables', 'piece', 30),
  ('00000000-0000-4000-8000-000000000004', 'Rectangular table', 'Tables', 'piece', 40),
  ('00000000-0000-4000-8000-000000000005', 'Tent canopy', 'Tent', 'piece', 50),
  ('00000000-0000-4000-8000-000000000006', 'Side wall', 'Tent', 'piece', 60),
  ('00000000-0000-4000-8000-000000000007', 'Carpet', 'Flooring', 'piece', 70),
  ('00000000-0000-4000-8000-000000000008', 'Stage platform', 'Stage', 'piece', 80),
  ('00000000-0000-4000-8000-000000000009', 'LED light', 'Lighting', 'piece', 90),
  ('00000000-0000-4000-8000-000000000010', 'Ceiling fan', 'Electrical', 'piece', 100),
  ('00000000-0000-4000-8000-000000000011', 'Water cooler', 'Catering', 'piece', 110),
  ('00000000-0000-4000-8000-000000000012', 'Serving counter', 'Catering', 'piece', 120)
on conflict (id) do nothing;
