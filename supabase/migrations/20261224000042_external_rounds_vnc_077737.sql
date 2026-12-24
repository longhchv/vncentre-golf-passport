-- Điểm từng vòng của 14 giải (nguồn vgajunior.com; Vietnam Junior Open 2025 theo livescore VHandicap) cho VNC-077737.
update public.external_results r set rounds = v.rounds, updated_at = now()
from (values
  ('2026-08-02'::date, '{94,84,83}'::smallint[], 261),
  ('2026-07-18'::date, '{78,76,77}'::smallint[], 231),
  ('2026-06-12'::date, '{89,89,89}'::smallint[], 267),
  ('2026-05-08'::date, '{91,78,84}'::smallint[], 253),
  ('2025-12-26'::date, '{77,76}'::smallint[], 153),
  ('2025-11-08'::date, '{84,88}'::smallint[], 172),
  ('2025-09-13'::date, '{83,77}'::smallint[], 160),
  ('2025-08-01'::date, '{90,91,87}'::smallint[], 268),
  ('2025-06-17'::date, '{85,88,86}'::smallint[], 259),
  ('2025-04-19'::date, '{90,91}'::smallint[], 181),
  ('2025-02-22'::date, '{84,86}'::smallint[], 170),
  ('2024-12-20'::date, '{85,84}'::smallint[], 169),
  ('2024-04-20'::date, '{83,82}'::smallint[], 165),
  ('2023-03-04'::date, '{101,111}'::smallint[], 212)
) as v(played_on, rounds, strokes)
where r.student_id = public.vnc_student_id('077737') and r.played_on = v.played_on and r.strokes = v.strokes and r.rounds is null;
