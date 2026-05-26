
SELECT
   f.city
  ,f.service_departure_date
  ,r.route_short_name
  ,t.trip_headsign
  ,s.stop_name
  ,f.stop_sequence
  ,f.service_departure_hour
  ,f.service_departure_minute
  ,f.delay_from_agency
  ,f.calculated_delay
FROM transport_dwh_prd.gold_dwh.delays_facts f
INNER JOIN transport_dwh_prd.gold_dwh.delays_agency a
    ON f.source_agency_id = a.source_agency_id
INNER JOIN transport_dwh_prd.gold_dwh.delays_routes r
    ON f.source_route_id = r.source_route_id
INNER JOIN transport_dwh_prd.gold_dwh.delays_stops s
    ON f.source_stop_id = s.source_stop_id
INNER JOIN transport_dwh_prd.gold_dwh.delays_trips t
    ON f.trip_id = t.trip_id
ORDER BY f.service_departure_date, r.route_short_name, f.trip_id, f.stop_sequence
LIMIT 1000
