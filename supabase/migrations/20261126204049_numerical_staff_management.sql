BEGIN;

ALTER TABLE cms_private.numerical_associations
 DROP CONSTRAINT numerical_associations_status_check,
 ADD CONSTRAINT numerical_associations_status_check CHECK (status IN ('confirmed','paused','ambiguous','missing'));

CREATE FUNCTION cms_private.staff_calculation_catalog() RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
-- BEGIN GENERATED CALCULATIONS
 SELECT '[
  {"field":"clothing_cost","key":"clothing","label":"Interview apparel","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"clothing","calculation":{"amount":60,"series":"CUUR0000SAA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SAA"},
  {"field":"amount","key":"rent:Alex","label":"Rent profile · 1 bedroom(s), 50% share (Alex)","definition":{"contract":"numerical-provider-v1","kind":"rent","profile":"Alex","calculation":{"zipCodes":["30327","30328","30338","30342","30346","30350"],"household":{"bedrooms":1,"share":0.5}}},"provider":"RentCast"},
  {"field":"amount","key":"rent:Sofia","label":"Rent profile · 2 bedroom(s), 50% share (Sofia)","definition":{"contract":"numerical-provider-v1","kind":"rent","profile":"Sofia","calculation":{"zipCodes":["30327","30328","30338","30342","30346","30350"],"household":{"bedrooms":2,"share":0.5}}},"provider":"RentCast"},
  {"field":"amount","key":"rent:Jordan","label":"Rent profile · 2 bedroom(s), 100% share (Jordan)","definition":{"contract":"numerical-provider-v1","kind":"rent","profile":"Jordan","calculation":{"zipCodes":["30327","30328","30338","30342","30346","30350"],"household":{"bedrooms":2,"share":1}}},"provider":"RentCast"},
  {"field":"amount","key":"rent:Patricia","label":"Rent profile · 1 bedroom(s), 100% share (Patricia)","definition":{"contract":"numerical-provider-v1","kind":"rent","profile":"Patricia","calculation":{"zipCodes":["30327","30328","30338","30342","30346","30350"],"household":{"bedrooms":1,"share":1}}},"provider":"RentCast"},
  {"field":"late_fee_amount","key":"D006:fee","label":"Rent is due late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D006:fee","calculation":{"amount":35,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":35,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D007:bill","label":"Keeping the lights on","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D007:bill","calculation":{"amount":145,"series":"CUUR0000SAH","source":"eia","baselinePeriod":"2026-10"}},"provider":"EIA residential electricity"},
  {"field":"late_fee_amount","key":"D007:fee","label":"Keeping the lights on late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D007:fee","calculation":{"amount":10,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":10,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D008:bill","label":"The water bill","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D008:bill","calculation":{"amount":68,"series":"CUUR0000SEHG01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":68,"baseline_period":"2026-10","series":"CUUR0000SEHG01"},
  {"field":"late_fee_amount","key":"D008:fee","label":"The water bill late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D008:fee","calculation":{"amount":8,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":8,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D009:bill","label":"Staying connected","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D009:bill","calculation":{"amount":100,"series":"CUUR0000SEED03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":100,"baseline_period":"2026-10","series":"CUUR0000SEED03"},
  {"field":"late_fee_amount","key":"D009:fee","label":"Staying connected late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D009:fee","calculation":{"amount":5,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":5,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D010:bill","label":"The internet bill","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D010:bill","calculation":{"amount":65,"series":"CUUR0000SEEE03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":65,"baseline_period":"2026-10","series":"CUUR0000SEEE03"},
  {"field":"late_fee_amount","key":"D010:fee","label":"The internet bill late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D010:fee","calculation":{"amount":7,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":7,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D011:bill","label":"Car insurance is due","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D011:bill","calculation":{"amount":130,"series":"CUUR0000SETE","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":130,"baseline_period":"2026-10","series":"CUUR0000SETE"},
  {"field":"amount","key":"D012:bill","label":"A clinic bill arrives","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D012:bill","calculation":{"amount":190,"series":"CUUR0000SEMC01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":190,"baseline_period":"2026-10","series":"CUUR0000SEMC01"},
  {"field":"amount","key":"D013:bill","label":"The childcare bill","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D013:bill","calculation":{"amount":260,"series":"CUUR0000SEEB03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":260,"baseline_period":"2026-10","series":"CUUR0000SEEB03"},
  {"field":"late_fee_amount","key":"D013:fee","label":"The childcare bill late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D013:fee","calculation":{"amount":25,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D014:bill","label":"Maya''s school meal balance","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D014:bill","calculation":{"amount":62,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":62,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D015:bill","label":"The repair bill","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D015:bill","calculation":{"amount":240,"series":"CUUR0000SETD03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":240,"baseline_period":"2026-10","series":"CUUR0000SETD03"},
  {"field":"amount","key":"D018:bill","label":"The gas bill","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D018:bill","calculation":{"amount":75,"series":"CUUR0000SEHF02","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":75,"baseline_period":"2026-10","series":"CUUR0000SEHF02"},
  {"field":"late_fee_amount","key":"D018:fee","label":"The gas bill late fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D018:fee","calculation":{"amount":9,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":9,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"amount","key":"D020:bill","label":"A medical bill remains","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D020:bill","calculation":{"amount":320,"series":"CUUR0000SEMC01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":320,"baseline_period":"2026-10","series":"CUUR0000SEMC01"},
  {"field":"balance_change","key":"D021-REPAIR","label":"The car will not start · Pay for the repair","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D021-REPAIR","calculation":{"amount":620,"series":"CUUR0000SETD","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":620,"baseline_period":"2026-10","series":"CUUR0000SETD"},
  {"field":"upfront_cost","key":"D021-REPAIR","label":"The car will not start · Pay for the repair","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D021-REPAIR","calculation":{"amount":620,"series":"CUUR0000SETD","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":620,"baseline_period":"2026-10","series":"CUUR0000SETD"},
  {"field":"balance_change","key":"D021-TRANSIT","label":"The car will not start · Use MARTA this month with a 30-day pass","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D021-TRANSIT","calculation":{"amount":95,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":95,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"upfront_cost","key":"D021-TRANSIT","label":"The car will not start · Use MARTA this month with a 30-day pass","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D021-TRANSIT","calculation":{"amount":95,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":95,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"balance_change","key":"D022-TREAT","label":"An unexpected dental expense · Pay for the quoted treatment","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D022-TREAT","calculation":{"amount":480,"series":"CUUR0000SEMC02","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":480,"baseline_period":"2026-10","series":"CUUR0000SEMC02"},
  {"field":"upfront_cost","key":"D022-TREAT","label":"An unexpected dental expense · Pay for the quoted treatment","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D022-TREAT","calculation":{"amount":480,"series":"CUUR0000SEMC02","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":480,"baseline_period":"2026-10","series":"CUUR0000SEMC02"},
  {"field":"balance_change","key":"D022-ASSESS","label":"An unexpected dental expense · Pay for an assessment only","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D022-ASSESS","calculation":{"amount":90,"series":"CUUR0000SEMC02","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":90,"baseline_period":"2026-10","series":"CUUR0000SEMC02"},
  {"field":"upfront_cost","key":"D022-ASSESS","label":"An unexpected dental expense · Pay for an assessment only","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D022-ASSESS","calculation":{"amount":90,"series":"CUUR0000SEMC02","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":90,"baseline_period":"2026-10","series":"CUUR0000SEMC02"},
  {"field":"balance_change","key":"D024-TRAVEL","label":"A family emergency · Pay for the trip","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D024-TRAVEL","calculation":{"amount":360,"series":"CUUR0000SETG","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":360,"baseline_period":"2026-10","series":"CUUR0000SETG"},
  {"field":"upfront_cost","key":"D024-TRAVEL","label":"A family emergency · Pay for the trip","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D024-TRAVEL","calculation":{"amount":360,"series":"CUUR0000SETG","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":360,"baseline_period":"2026-10","series":"CUUR0000SETG"},
  {"field":"balance_change","key":"D025-AGENCY","label":"Childcare falls through · Arrange three hours of after-school care on each of the two days","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D025-AGENCY","calculation":{"amount":129.96,"series":"CUUR0000SEEB03","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":129.96,"baseline_period":"2026-10","series":"CUUR0000SEEB03"},
  {"field":"upfront_cost","key":"D025-AGENCY","label":"Childcare falls through · Arrange three hours of after-school care on each of the two days","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D025-AGENCY","calculation":{"amount":129.96,"series":"CUUR0000SEEB03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":129.96,"baseline_period":"2026-10","series":"CUUR0000SEEB03"},
  {"field":"balance_change","key":"D025-SHORT","label":"Childcare falls through · Arrange 90 minutes of care each day and agree on earlier shifts with your employer","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D025-SHORT","calculation":{"amount":64.98,"series":"CUUR0000SEEB03","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":64.98,"baseline_period":"2026-10","series":"CUUR0000SEEB03"},
  {"field":"upfront_cost","key":"D025-SHORT","label":"Childcare falls through · Arrange 90 minutes of care each day and agree on earlier shifts with your employer","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D025-SHORT","calculation":{"amount":64.98,"series":"CUUR0000SEEB03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":64.98,"baseline_period":"2026-10","series":"CUUR0000SEEB03"},
  {"field":"balance_change","key":"D026-NEW","label":"Time for new tires · Buy the new set","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D026-NEW","calculation":{"amount":520,"series":"CUUR0000SETC01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":520,"baseline_period":"2026-10","series":"CUUR0000SETC01"},
  {"field":"upfront_cost","key":"D026-NEW","label":"Time for new tires · Buy the new set","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D026-NEW","calculation":{"amount":520,"series":"CUUR0000SETC01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":520,"baseline_period":"2026-10","series":"CUUR0000SETC01"},
  {"field":"balance_change","key":"D026-LOWER","label":"Time for new tires · Buy the lower-cost set","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D026-LOWER","calculation":{"amount":310,"series":"CUUR0000SETC01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":310,"baseline_period":"2026-10","series":"CUUR0000SETC01"},
  {"field":"upfront_cost","key":"D026-LOWER","label":"Time for new tires · Buy the lower-cost set","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D026-LOWER","calculation":{"amount":310,"series":"CUUR0000SETC01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":310,"baseline_period":"2026-10","series":"CUUR0000SETC01"},
  {"field":"balance_change","key":"D027-STANDARD","label":"Broken work shoes · Buy replacement work shoes","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D027-STANDARD","calculation":{"amount":90,"series":"CUUR0000SEAE","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":90,"baseline_period":"2026-10","series":"CUUR0000SEAE"},
  {"field":"upfront_cost","key":"D027-STANDARD","label":"Broken work shoes · Buy replacement work shoes","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D027-STANDARD","calculation":{"amount":90,"series":"CUUR0000SEAE","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":90,"baseline_period":"2026-10","series":"CUUR0000SEAE"},
  {"field":"balance_change","key":"D027-REPAIR","label":"Broken work shoes · Repair your current work shoes","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D027-REPAIR","calculation":{"amount":25,"series":"CUUR0000SEAE","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SEAE"},
  {"field":"upfront_cost","key":"D027-REPAIR","label":"Broken work shoes · Repair your current work shoes","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D027-REPAIR","calculation":{"amount":25,"series":"CUUR0000SEAE","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SEAE"},
  {"field":"balance_change","key":"D028-FIX","label":"A plumbing problem · Pay for the full quoted repair","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D028-FIX","calculation":{"amount":410,"series":"CUUR0000SEHP","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":410,"baseline_period":"2026-10","series":"CUUR0000SEHP"},
  {"field":"upfront_cost","key":"D028-FIX","label":"A plumbing problem · Pay for the full quoted repair","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D028-FIX","calculation":{"amount":410,"series":"CUUR0000SEHP","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":410,"baseline_period":"2026-10","series":"CUUR0000SEHP"},
  {"field":"balance_change","key":"D028-TEMP","label":"A plumbing problem · Pay for the temporary workaround","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D028-TEMP","calculation":{"amount":75,"series":"CUUR0000SEHP","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":75,"baseline_period":"2026-10","series":"CUUR0000SEHP"},
  {"field":"upfront_cost","key":"D028-TEMP","label":"A plumbing problem · Pay for the temporary workaround","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D028-TEMP","calculation":{"amount":75,"series":"CUUR0000SEHP","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":75,"baseline_period":"2026-10","series":"CUUR0000SEHP"},
  {"field":"balance_change","key":"D029-FULL","label":"An unexpected appointment for Maya · Pay for the full appointment","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D029-FULL","calculation":{"amount":380,"series":"CUUR0000SEMC04","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":380,"baseline_period":"2026-10","series":"CUUR0000SEMC04"},
  {"field":"upfront_cost","key":"D029-FULL","label":"An unexpected appointment for Maya · Pay for the full appointment","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D029-FULL","calculation":{"amount":380,"series":"CUUR0000SEMC04","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":380,"baseline_period":"2026-10","series":"CUUR0000SEMC04"},
  {"field":"balance_change","key":"D029-INITIAL","label":"An unexpected appointment for Maya · Pay for the initial appointment","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D029-INITIAL","calculation":{"amount":120,"series":"CUUR0000SEMC04","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":120,"baseline_period":"2026-10","series":"CUUR0000SEMC04"},
  {"field":"upfront_cost","key":"D029-INITIAL","label":"An unexpected appointment for Maya · Pay for the initial appointment","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D029-INITIAL","calculation":{"amount":120,"series":"CUUR0000SEMC04","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":120,"baseline_period":"2026-10","series":"CUUR0000SEMC04"},
  {"field":"balance_change","key":"D030-REPLACE","label":"A broken laptop · Buy the replacement","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D030-REPLACE","calculation":{"amount":600,"series":"CUUR0000SEEE01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":600,"baseline_period":"2026-10","series":"CUUR0000SEEE01"},
  {"field":"upfront_cost","key":"D030-REPLACE","label":"A broken laptop · Buy the replacement","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D030-REPLACE","calculation":{"amount":600,"series":"CUUR0000SEEE01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":600,"baseline_period":"2026-10","series":"CUUR0000SEEE01"},
  {"field":"balance_change","key":"D030-REPAIR","label":"A broken laptop · Pay for the repair","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D030-REPAIR","calculation":{"amount":180,"series":"CUUR0000SEEE01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":180,"baseline_period":"2026-10","series":"CUUR0000SEEE01"},
  {"field":"upfront_cost","key":"D030-REPAIR","label":"A broken laptop · Pay for the repair","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D030-REPAIR","calculation":{"amount":180,"series":"CUUR0000SEEE01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":180,"baseline_period":"2026-10","series":"CUUR0000SEEE01"},
  {"field":"balance_change","key":"D032-FULL","label":"A larger share to cover · Pay the larger share","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D032-FULL","calculation":{"amount":420,"series":"CUUR0000SEHA","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":420,"baseline_period":"2026-10","series":"CUUR0000SEHA"},
  {"field":"upfront_cost","key":"D032-FULL","label":"A larger share to cover · Pay the larger share","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D032-FULL","calculation":{"amount":420,"series":"CUUR0000SEHA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":420,"baseline_period":"2026-10","series":"CUUR0000SEHA"},
  {"field":"balance_change","key":"D032-SMALL","label":"A larger share to cover · Pay the smaller agreed contribution","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D032-SMALL","calculation":{"amount":180,"series":"CUUR0000SEHA","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":180,"baseline_period":"2026-10","series":"CUUR0000SEHA"},
  {"field":"upfront_cost","key":"D032-SMALL","label":"A larger share to cover · Pay the smaller agreed contribution","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D032-SMALL","calculation":{"amount":180,"series":"CUUR0000SEHA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":180,"baseline_period":"2026-10","series":"CUUR0000SEHA"},
  {"field":"balance_change","key":"D033-REPLACE","label":"A damaged small kitchen appliance · Buy the same model","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D033-REPLACE","calculation":{"amount":80,"series":"CUUR0000SEHK","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":80,"baseline_period":"2026-10","series":"CUUR0000SEHK"},
  {"field":"upfront_cost","key":"D033-REPLACE","label":"A damaged small kitchen appliance · Buy the same model","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D033-REPLACE","calculation":{"amount":80,"series":"CUUR0000SEHK","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":80,"baseline_period":"2026-10","series":"CUUR0000SEHK"},
  {"field":"balance_change","key":"D033-CHEAPER","label":"A damaged small kitchen appliance · Buy a cheaper model","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D033-CHEAPER","calculation":{"amount":50,"series":"CUUR0000SEHK","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":50,"baseline_period":"2026-10","series":"CUUR0000SEHK"},
  {"field":"upfront_cost","key":"D033-CHEAPER","label":"A damaged small kitchen appliance · Buy a cheaper model","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D033-CHEAPER","calculation":{"amount":50,"series":"CUUR0000SEHK","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":50,"baseline_period":"2026-10","series":"CUUR0000SEHK"},
  {"field":"balance_change","key":"D034-FULL","label":"A broken dresser · Buy the complete replacement","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D034-FULL","calculation":{"amount":279.99,"series":"CUUR0000SEHJ01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":279.99,"baseline_period":"2026-10","series":"CUUR0000SEHJ01"},
  {"field":"upfront_cost","key":"D034-FULL","label":"A broken dresser · Buy the complete replacement","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D034-FULL","calculation":{"amount":279.99,"series":"CUUR0000SEHJ01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":279.99,"baseline_period":"2026-10","series":"CUUR0000SEHJ01"},
  {"field":"balance_change","key":"D034-BASIC","label":"A broken dresser · Buy the basic option","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D034-BASIC","calculation":{"amount":165,"series":"CUUR0000SEHJ01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":165,"baseline_period":"2026-10","series":"CUUR0000SEHJ01"},
  {"field":"upfront_cost","key":"D034-BASIC","label":"A broken dresser · Buy the basic option","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D034-BASIC","calculation":{"amount":165,"series":"CUUR0000SEHJ01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":165,"baseline_period":"2026-10","series":"CUUR0000SEHJ01"},
  {"field":"balance_change","key":"D035-FULL","label":"Groceries lost · Replace all of the items","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D035-FULL","calculation":{"amount":165,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":165,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"upfront_cost","key":"D035-FULL","label":"Groceries lost · Replace all of the items","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D035-FULL","calculation":{"amount":165,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":165,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"balance_change","key":"D035-SMALL","label":"Groceries lost · Buy only the immediate essentials","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D035-SMALL","calculation":{"amount":65,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":65,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"upfront_cost","key":"D035-SMALL","label":"Groceries lost · Buy only the immediate essentials","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D035-SMALL","calculation":{"amount":65,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":65,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"balance_change","key":"D036-FULL","label":"A full grocery basket? · Buy all your planned items","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D036-FULL","calculation":{"amount":95,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":95,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"upfront_cost","key":"D036-FULL","label":"A full grocery basket? · Buy all your planned items","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D036-FULL","calculation":{"amount":95,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":95,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"balance_change","key":"D036-SMALL","label":"A full grocery basket? · Buy just the items needed for now","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D036-SMALL","calculation":{"amount":50,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":50,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"upfront_cost","key":"D036-SMALL","label":"A full grocery basket? · Buy just the items needed for now","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D036-SMALL","calculation":{"amount":50,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":50,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"balance_change","key":"D039-PAY","label":"School Activities · Pay the soccer team fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D039-PAY","calculation":{"amount":150,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":150,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"upfront_cost","key":"D039-PAY","label":"School Activities · Pay the soccer team fee","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D039-PAY","calculation":{"amount":150,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":150,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"balance_change","key":"D040-BUY","label":"Worn-out coat · Buy a replacement coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D040-BUY","calculation":{"amount":60,"series":"CUUR0000SAA","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SAA"},
  {"field":"upfront_cost","key":"D040-BUY","label":"Worn-out coat · Buy a replacement coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D040-BUY","calculation":{"amount":60,"series":"CUUR0000SAA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SAA"},
  {"field":"balance_change","key":"D040-REPAIR","label":"Worn-out coat · Repair your current coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D040-REPAIR","calculation":{"amount":25,"series":"CUUR0000SAA","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SAA"},
  {"field":"upfront_cost","key":"D040-REPAIR","label":"Worn-out coat · Repair your current coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D040-REPAIR","calculation":{"amount":25,"series":"CUUR0000SAA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SAA"},
  {"field":"balance_change","key":"D042-FULL","label":"School supplies for Maya · Buy the full supply set","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D042-FULL","calculation":{"amount":48,"series":"CUUR0000SEEA","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":48,"baseline_period":"2026-10","series":"CUUR0000SEEA"},
  {"field":"upfront_cost","key":"D042-FULL","label":"School supplies for Maya · Buy the full supply set","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D042-FULL","calculation":{"amount":48,"series":"CUUR0000SEEA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":48,"baseline_period":"2026-10","series":"CUUR0000SEEA"},
  {"field":"balance_change","key":"D042-BASIC","label":"School supplies for Maya · Buy only some of the items","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D042-BASIC","calculation":{"amount":22,"series":"CUUR0000SEEA","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":22,"baseline_period":"2026-10","series":"CUUR0000SEEA"},
  {"field":"upfront_cost","key":"D042-BASIC","label":"School supplies for Maya · Buy only some of the items","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D042-BASIC","calculation":{"amount":22,"series":"CUUR0000SEEA","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":22,"baseline_period":"2026-10","series":"CUUR0000SEEA"},
  {"field":"balance_change","key":"D043-GIFT","label":"A family birthday · Buy the gift you planned","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D043-GIFT","calculation":{"amount":35,"series":"CUUR0000SS33032","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":35,"baseline_period":"2026-10","series":"CUUR0000SS33032"},
  {"field":"upfront_cost","key":"D043-GIFT","label":"A family birthday · Buy the gift you planned","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D043-GIFT","calculation":{"amount":35,"series":"CUUR0000SS33032","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":35,"baseline_period":"2026-10","series":"CUUR0000SS33032"},
  {"field":"balance_change","key":"D043-SMALL","label":"A family birthday · Choose a smaller gift","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D043-SMALL","calculation":{"amount":10,"series":"CUUR0000SS33032","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":10,"baseline_period":"2026-10","series":"CUUR0000SS33032"},
  {"field":"upfront_cost","key":"D043-SMALL","label":"A family birthday · Choose a smaller gift","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D043-SMALL","calculation":{"amount":10,"series":"CUUR0000SS33032","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":10,"baseline_period":"2026-10","series":"CUUR0000SS33032"},
  {"field":"balance_change","key":"D044-DIRECT","label":"Getting to an appointment · Pay for a direct ride","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D044-DIRECT","calculation":{"amount":32,"series":"CUUR0000SETG","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":32,"baseline_period":"2026-10","series":"CUUR0000SETG"},
  {"field":"upfront_cost","key":"D044-DIRECT","label":"Getting to an appointment · Pay for a direct ride","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D044-DIRECT","calculation":{"amount":32,"series":"CUUR0000SETG","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":32,"baseline_period":"2026-10","series":"CUUR0000SETG"},
  {"field":"balance_change","key":"D044-TRANSIT","label":"Getting to an appointment · Take the transit route","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D044-TRANSIT","calculation":{"amount":5,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":5,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"upfront_cost","key":"D044-TRANSIT","label":"Getting to an appointment · Take the transit route","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D044-TRANSIT","calculation":{"amount":5,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":5,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"balance_change","key":"D045-NEW","label":"A coat for Maya · Buy the new coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D045-NEW","calculation":{"amount":60,"series":"CUUR0000SEAD","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SEAD"},
  {"field":"upfront_cost","key":"D045-NEW","label":"A coat for Maya · Buy the new coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D045-NEW","calculation":{"amount":60,"series":"CUUR0000SEAD","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SEAD"},
  {"field":"balance_change","key":"D045-USED","label":"A coat for Maya · Buy the secondhand coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D045-USED","calculation":{"amount":24,"series":"CUUR0000SEAD","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":24,"baseline_period":"2026-10","series":"CUUR0000SEAD"},
  {"field":"upfront_cost","key":"D045-USED","label":"A coat for Maya · Buy the secondhand coat","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D045-USED","calculation":{"amount":24,"series":"CUUR0000SEAD","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":24,"baseline_period":"2026-10","series":"CUUR0000SEAD"},
  {"field":"balance_change","key":"D046-PACK","label":"Packing lunch or buying it? · Buy ingredients and pack lunches","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D046-PACK","calculation":{"amount":26,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":26,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"upfront_cost","key":"D046-PACK","label":"Packing lunch or buying it? · Buy ingredients and pack lunches","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D046-PACK","calculation":{"amount":26,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":26,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"balance_change","key":"D046-BUY","label":"Packing lunch or buying it? · Get lunch out with your coworkers","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D046-BUY","calculation":{"amount":55,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":55,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"upfront_cost","key":"D046-BUY","label":"Packing lunch or buying it? · Get lunch out with your coworkers","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D046-BUY","calculation":{"amount":55,"series":"CUUR0000SAF11","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":55,"baseline_period":"2026-10","series":"CUUR0000SAF11"},
  {"field":"balance_change","key":"D047-REPLACE","label":"A broken bag · Buy the replacement bag","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D047-REPLACE","calculation":{"amount":45,"series":"CUUR0000SEGE","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":45,"baseline_period":"2026-10","series":"CUUR0000SEGE"},
  {"field":"upfront_cost","key":"D047-REPLACE","label":"A broken bag · Buy the replacement bag","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D047-REPLACE","calculation":{"amount":45,"series":"CUUR0000SEGE","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":45,"baseline_period":"2026-10","series":"CUUR0000SEGE"},
  {"field":"balance_change","key":"D047-REPAIR","label":"A broken bag · Repair the existing bag","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D047-REPAIR","calculation":{"amount":15,"series":"CUUR0000SEGE","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":15,"baseline_period":"2026-10","series":"CUUR0000SEGE"},
  {"field":"upfront_cost","key":"D047-REPAIR","label":"A broken bag · Repair the existing bag","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D047-REPAIR","calculation":{"amount":15,"series":"CUUR0000SEGE","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":15,"baseline_period":"2026-10","series":"CUUR0000SEGE"},
  {"field":"balance_change","key":"D048-MEALS","label":"Meals for Maya · Buy the prepared meal allocation","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D048-MEALS","calculation":{"amount":42,"series":"CUUR0000SEFV03","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":42,"baseline_period":"2026-10","series":"CUUR0000SEFV03"},
  {"field":"upfront_cost","key":"D048-MEALS","label":"Meals for Maya · Buy the prepared meal allocation","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D048-MEALS","calculation":{"amount":42,"series":"CUUR0000SEFV03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":42,"baseline_period":"2026-10","series":"CUUR0000SEFV03"},
  {"field":"balance_change","key":"D048-COOK","label":"Meals for Maya · Buy ingredients and prepare the meals","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D048-COOK","calculation":{"amount":24,"series":"CUUR0000SEFV03","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":24,"baseline_period":"2026-10","series":"CUUR0000SEFV03"},
  {"field":"upfront_cost","key":"D048-COOK","label":"Meals for Maya · Buy ingredients and prepare the meals","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D048-COOK","calculation":{"amount":24,"series":"CUUR0000SEFV03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":24,"baseline_period":"2026-10","series":"CUUR0000SEFV03"},
  {"field":"balance_change","key":"D049-FEE","label":"A fee to access your money · Use the fee-charging access option","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D049-FEE","calculation":{"amount":9,"series":"CUUR0000SS68021","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":9,"baseline_period":"2026-10","series":"CUUR0000SS68021"},
  {"field":"upfront_cost","key":"D049-FEE","label":"A fee to access your money · Use the fee-charging access option","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D049-FEE","calculation":{"amount":9,"series":"CUUR0000SS68021","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":9,"baseline_period":"2026-10","series":"CUUR0000SS68021"},
  {"field":"balance_change","key":"D050-LARGE","label":"Running low on essentials · Buy the larger pack","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D050-LARGE","calculation":{"amount":32,"series":"CUUR0000SEGB","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":32,"baseline_period":"2026-10","series":"CUUR0000SEGB"},
  {"field":"upfront_cost","key":"D050-LARGE","label":"Running low on essentials · Buy the larger pack","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D050-LARGE","calculation":{"amount":32,"series":"CUUR0000SEGB","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":32,"baseline_period":"2026-10","series":"CUUR0000SEGB"},
  {"field":"balance_change","key":"D050-SMALL","label":"Running low on essentials · Buy the smaller pack","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D050-SMALL","calculation":{"amount":14,"series":"CUUR0000SEGB","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":14,"baseline_period":"2026-10","series":"CUUR0000SEGB"},
  {"field":"upfront_cost","key":"D050-SMALL","label":"Running low on essentials · Buy the smaller pack","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D050-SMALL","calculation":{"amount":14,"series":"CUUR0000SEGB","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":14,"baseline_period":"2026-10","series":"CUUR0000SEGB"},
  {"field":"balance_change","key":"D051-ATTEND","label":"A chance to learn · Pay for and attend the workshop","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D051-ATTEND","calculation":{"amount":45,"series":"CUUR0000SERF03","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":45,"baseline_period":"2026-10","series":"CUUR0000SERF03"},
  {"field":"upfront_cost","key":"D051-ATTEND","label":"A chance to learn · Pay for and attend the workshop","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D051-ATTEND","calculation":{"amount":45,"series":"CUUR0000SERF03","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":45,"baseline_period":"2026-10","series":"CUUR0000SERF03"},
  {"field":"balance_change","key":"D053-FULL","label":"A holiday meal · Buy the planned holiday meal","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D053-FULL","calculation":{"amount":85,"series":"CUUR0000SEFF02","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":85,"baseline_period":"2026-10","series":"CUUR0000SEFF02"},
  {"field":"upfront_cost","key":"D053-FULL","label":"A holiday meal · Buy the planned holiday meal","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D053-FULL","calculation":{"amount":85,"series":"CUUR0000SEFF02","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":85,"baseline_period":"2026-10","series":"CUUR0000SEFF02"},
  {"field":"balance_change","key":"D053-SMALL","label":"A holiday meal · Choose the smaller holiday meal","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D053-SMALL","calculation":{"amount":38,"series":"CUUR0000SEFF02","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":38,"baseline_period":"2026-10","series":"CUUR0000SEFF02"},
  {"field":"upfront_cost","key":"D053-SMALL","label":"A holiday meal · Choose the smaller holiday meal","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D053-SMALL","calculation":{"amount":38,"series":"CUUR0000SEFF02","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":38,"baseline_period":"2026-10","series":"CUUR0000SEFF02"},
  {"field":"balance_change","key":"D054-NEW","label":"Clothes need replacing · Buy the new item","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D054-NEW","calculation":{"amount":55,"series":"CUUR0000SA311","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":55,"baseline_period":"2026-10","series":"CUUR0000SA311"},
  {"field":"upfront_cost","key":"D054-NEW","label":"Clothes need replacing · Buy the new item","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D054-NEW","calculation":{"amount":55,"series":"CUUR0000SA311","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":55,"baseline_period":"2026-10","series":"CUUR0000SA311"},
  {"field":"balance_change","key":"D054-USED","label":"Clothes need replacing · Buy the secondhand item","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D054-USED","calculation":{"amount":20,"series":"CUUR0000SA311","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":20,"baseline_period":"2026-10","series":"CUUR0000SA311"},
  {"field":"upfront_cost","key":"D054-USED","label":"Clothes need replacing · Buy the secondhand item","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D054-USED","calculation":{"amount":20,"series":"CUUR0000SA311","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":20,"baseline_period":"2026-10","series":"CUUR0000SA311"},
  {"field":"balance_change","key":"D055-FULL","label":"Someone asks for help · Give the requested help","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D055-FULL","calculation":{"amount":60,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"upfront_cost","key":"D055-FULL","label":"Someone asks for help · Give the requested help","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D055-FULL","calculation":{"amount":60,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":60,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"balance_change","key":"D055-SMALL","label":"Someone asks for help · Give a smaller amount","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D055-SMALL","calculation":{"amount":20,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":20,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"upfront_cost","key":"D055-SMALL","label":"Someone asks for help · Give a smaller amount","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D055-SMALL","calculation":{"amount":20,"series":"CUUR0000SA0","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":20,"baseline_period":"2026-10","series":"CUUR0000SA0"},
  {"field":"balance_change","key":"D056-PLANNED","label":"A holiday gift for Maya · Buy the planned gift","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D056-PLANNED","calculation":{"amount":65,"series":"CUUR0000SERE01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":65,"baseline_period":"2026-10","series":"CUUR0000SERE01"},
  {"field":"upfront_cost","key":"D056-PLANNED","label":"A holiday gift for Maya · Buy the planned gift","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D056-PLANNED","calculation":{"amount":65,"series":"CUUR0000SERE01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":65,"baseline_period":"2026-10","series":"CUUR0000SERE01"},
  {"field":"balance_change","key":"D056-MODEST","label":"A holiday gift for Maya · Buy the modest alternative","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D056-MODEST","calculation":{"amount":18,"series":"CUUR0000SERE01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":18,"baseline_period":"2026-10","series":"CUUR0000SERE01"},
  {"field":"upfront_cost","key":"D056-MODEST","label":"A holiday gift for Maya · Buy the modest alternative","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D056-MODEST","calculation":{"amount":18,"series":"CUUR0000SERE01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":18,"baseline_period":"2026-10","series":"CUUR0000SERE01"},
  {"field":"balance_change","key":"D058-LARGE","label":"Laundry supplies are running low · Buy the larger quantity","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D058-LARGE","calculation":{"amount":28,"series":"CUUR0000SEHN01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":28,"baseline_period":"2026-10","series":"CUUR0000SEHN01"},
  {"field":"upfront_cost","key":"D058-LARGE","label":"Laundry supplies are running low · Buy the larger quantity","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D058-LARGE","calculation":{"amount":28,"series":"CUUR0000SEHN01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":28,"baseline_period":"2026-10","series":"CUUR0000SEHN01"},
  {"field":"balance_change","key":"D058-SMALL","label":"Laundry supplies are running low · Buy the immediate amount","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D058-SMALL","calculation":{"amount":12,"series":"CUUR0000SEHN01","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":12,"baseline_period":"2026-10","series":"CUUR0000SEHN01"},
  {"field":"upfront_cost","key":"D058-SMALL","label":"Laundry supplies are running low · Buy the immediate amount","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D058-SMALL","calculation":{"amount":12,"series":"CUUR0000SEHN01","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":12,"baseline_period":"2026-10","series":"CUUR0000SEHN01"},
  {"field":"balance_change","key":"D059-OUT","label":"Time with a friend · Pay for the planned outing","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D059-OUT","calculation":{"amount":25,"series":"CUUR0000SEFV","source":"cpi","baselinePeriod":"2026-10"},"sign":-1},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SEFV"},
  {"field":"upfront_cost","key":"D059-OUT","label":"Time with a friend · Pay for the planned outing","definition":{"contract":"numerical-provider-v1","kind":"slot","key":"D059-OUT","calculation":{"amount":25,"series":"CUUR0000SEFV","source":"cpi","baselinePeriod":"2026-10"}},"provider":"BLS Consumer Price Index","baseline":25,"baseline_period":"2026-10","series":"CUUR0000SEFV"}
]'::jsonb;
-- END GENERATED CALCULATIONS
$$;

-- Destination compatibility is checked again at mutation time. The browser
-- submits a selection key only, and cannot supply calculation parameters.
CREATE FUNCTION cms_private.staff_calculations(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE destination jsonb;
BEGIN
 IF p_table IS NULL OR p_column IS NULL OR (p_table,p_column) NOT IN (('choices','balance_change'),('choices','upfront_cost'),
 ('jobs','median_hourly_wage'),('persona_expenses','amount'),('persona_expenses','late_fee_amount'),
 ('scenario_edition_prices','clothing_cost')) THEN RETURN '[]'; END IF;
 BEGIN
   destination:=cms_private.content_row(p_version,p_table,p_row);
 EXCEPTION WHEN no_data_found THEN destination:=NULL;
 END;
 IF destination IS NULL THEN RETURN '[]'; END IF;
 IF p_table='choices' AND (
    coalesce(destination->>'response_text','') ~ '\$[[:space:]]*[0-9]'
    OR coalesce(destination->>'choice_text','') ~ '\$[[:space:]]*[0-9]'
    OR EXISTS (SELECT 1 FROM public.scenarios sc LEFT JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
       WHERE sc.version_id=p_version AND sc.scenario_id=(destination->>'scenario_id')::uuid
       AND (m.library_key='D005' OR sc.title='Time to file taxes'))
 ) THEN RETURN '[]'; END IF;
 IF p_table='jobs' THEN
   IF destination->>'geography_level' IS DISTINCT FROM 'MSA'
     OR destination->>'soc_code' !~ '^[0-9]{2}-[0-9]{4}$'
     OR destination->>'area_code' !~ '^[0-9]{1,7}$'
     OR destination->>'median_hourly_wage' IS NULL THEN RETURN '[]'; END IF;
   RETURN jsonb_build_array(jsonb_build_object(
     'key','wage','label','Occupational median hourly wage','provider','BLS Occupational Employment and Wage Statistics',
     'context',concat(destination->>'title',' · ',destination->>'area_name'),
     'definition',jsonb_build_object('contract','numerical-provider-v1','kind','wage','soc',destination->>'soc_code','area',destination->>'area_code')));
 END IF;
 RETURN coalesce((SELECT jsonb_agg(item ORDER BY item->>'label',item->>'key')
  FROM jsonb_array_elements(cms_private.staff_calculation_catalog()) item WHERE item->>'field'=p_column),'[]');
END $$;

-- The wage adapter requests metropolitan OEUM series. Changing a saved
-- geographic level must hold the association even when its code stays the same.
CREATE FUNCTION cms_private.invalidate_wage_geography() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 UPDATE cms_private.numerical_associations SET status='ambiguous'
 WHERE version_id=NEW.version_id AND table_name='jobs' AND row_id=NEW.job_id
   AND column_name='median_hourly_wage';
 -- The existing job override trigger increments the association revision
 -- for this row change. The association audit records this state transition.
 RETURN NEW;
END $$;

REVOKE ALL ON FUNCTION cms_private.invalidate_wage_geography() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER cms_wage_geography_review AFTER UPDATE OF geography_level ON public.jobs
 FOR EACH ROW WHEN (OLD.geography_level IS DISTINCT FROM NEW.geography_level)
 EXECUTE FUNCTION cms_private.invalidate_wage_geography();

CREATE FUNCTION public.cms_set_numerical_connection(
 p_version uuid,p_revision integer,p_table text,p_row uuid,p_column text,p_action text,p_calculation text DEFAULT NULL
) RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE existing cms_private.numerical_associations; selected jsonb; src uuid;
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM 1 FROM cms_private.workspaces w JOIN public.content_versions v USING(version_id)
 WHERE w.version_id=p_version AND w.revision=p_revision AND v.status='draft' AND v.published_at IS NULL
 FOR UPDATE OF w;
 IF NOT FOUND THEN RAISE EXCEPTION 'Draft changed. Reload it before changing automatic updates.' USING ERRCODE='40001'; END IF;
 SELECT * INTO existing FROM cms_private.numerical_associations
 WHERE version_id=p_version AND table_name=p_table AND row_id=p_row AND column_name=p_column;
 IF p_action='pause' THEN
   IF existing.status IS DISTINCT FROM 'confirmed' THEN RAISE EXCEPTION 'Only a confirmed connection can be paused.'; END IF;
   UPDATE cms_private.numerical_associations SET status='paused'
   WHERE version_id=p_version AND association_id=existing.association_id;
   UPDATE cms_private.association_revisions SET revision=revision+1 WHERE version_id=p_version;
   UPDATE cms_private.workspaces SET revision=revision+1 WHERE version_id=p_version;
 ELSIF p_action='confirm' THEN
   SELECT item->'definition' INTO selected FROM jsonb_array_elements(
     cms_private.staff_calculations(p_version,p_table,p_row,p_column)) item WHERE item->>'key'=p_calculation;
   IF selected IS NULL THEN RAISE EXCEPTION 'This calculation is unavailable for the saved field or its current wording.'; END IF;
   IF selected=existing.definition THEN src:=existing.source_id; END IF;
   IF src IS NULL THEN
     SELECT source_id INTO src FROM cms_private.numerical_associations
     WHERE version_id=p_version AND definition=selected ORDER BY association_id LIMIT 1;
   END IF;
   PERFORM public.cms_confirm_numerical_association(p_version,p_revision,
     coalesce(existing.association_id,gen_random_uuid()),p_table,p_row,p_column,
     coalesce(src,gen_random_uuid()),selected,false);
 ELSE RAISE EXCEPTION 'Unsupported connection action.';
 END IF;
 RETURN p_revision+1;
END $$;

CREATE FUNCTION public.cms_numerical_field(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE destination jsonb; available jsonb; existing cms_private.numerical_associations;
 connected jsonb; history jsonb; events jsonb; latest jsonb; observed jsonb; issue text;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_table IS NULL OR p_column IS NULL OR (p_table,p_column) NOT IN (('choices','balance_change'),('choices','upfront_cost'),
 ('jobs','median_hourly_wage'),('persona_expenses','amount'),('persona_expenses','late_fee_amount'),
 ('scenario_edition_prices','clothing_cost')) THEN RAISE EXCEPTION 'Unsupported numerical field'; END IF;
 BEGIN
   destination:=cms_private.content_row(p_version,p_table,p_row);
 EXCEPTION WHEN no_data_found THEN destination:=NULL;
 END;
 available:=cms_private.staff_calculations(p_version,p_table,p_row,p_column);
 SELECT * INTO existing FROM cms_private.numerical_associations
 WHERE version_id=p_version AND table_name=p_table AND row_id=p_row AND column_name=p_column;
 IF FOUND THEN
   SELECT item INTO connected FROM jsonb_array_elements(available) item WHERE item->'definition'=existing.definition;
   IF connected IS NULL THEN
     SELECT item INTO connected FROM jsonb_array_elements(cms_private.staff_calculation_catalog()) item
     WHERE item->>'field'=p_column AND item->>'key'=existing.definition->>'key';
   END IF;
   IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(available) item WHERE item->'definition'=existing.definition) THEN
     issue:='The saved calculation or context needs review.';
   END IF;
   WITH RECURSIVE ancestors(version_id) AS (
     SELECT p_version UNION SELECT w.source_version FROM ancestors a JOIN cms_private.workspaces w USING(version_id)
   ), changes AS (
     SELECT f.before_cents,f.after_cents,o.recorded_at,f.version_id,
       coalesce(o.provenance->>'period',o.provenance#>>'{freshness,observationPeriod}') AS period
     FROM ancestors a JOIN cms_private.numerical_effects f USING(version_id)
     JOIN cms_private.numerical_observations o USING(observation_id)
     WHERE f.association_id=existing.association_id ORDER BY o.recorded_at DESC LIMIT 10
   ), attempts AS (
     SELECT op.operation_id,op.result_version,op.committed_at AS recorded_at,coalesce(op.result->>'status','published') AS outcome,
       raw.observation, item AS value
     FROM ancestors a JOIN cms_private.numerical_operations op ON a.version_id=op.source_version
     LEFT JOIN cms_private.provider_observations raw ON raw.request_id=op.operation_id
     LEFT JOIN LATERAL (SELECT item FROM jsonb_array_elements(op.payload->'observations') item
       WHERE item->>'source_id'=existing.source_id::text AND item#>'{provenance,association_definition}'=existing.definition) obs ON true
       WHERE EXISTS (SELECT 1 FROM cms_private.numerical_associations prior
       WHERE prior.version_id=op.source_version AND prior.association_id=existing.association_id
         AND prior.source_id=existing.source_id AND prior.definition=existing.definition)
     ORDER BY op.committed_at DESC
   )
   SELECT (SELECT jsonb_agg(to_jsonb(changes) ORDER BY recorded_at DESC) FROM changes),
     (SELECT jsonb_build_object('recorded_at',recorded_at,'outcome',outcome,'available',value IS NOT NULL,
       'warning', (SELECT warning->>'message' FROM jsonb_array_elements(
          coalesce(observation->'warnings','[]') || coalesce(observation->'errors','[]')) warning
        WHERE warning->>'source' IN (existing.definition->>'key',
          CASE existing.definition->>'kind' WHEN 'rent' THEN 'rentcast' WHEN 'wage' THEN 'wages'
            ELSE CASE existing.definition#>>'{calculation,source}' WHEN 'cpi' THEN 'bls' WHEN 'eia' THEN 'electricity' END END)
        ORDER BY (warning->>'source'=existing.definition->>'key') DESC NULLS LAST LIMIT 1)) FROM attempts LIMIT 1),
     (SELECT jsonb_build_object('cents',value->'value_cents','recorded_at',recorded_at,
       'period',coalesce(value#>>'{provenance,period}',value#>>'{provenance,freshness,observationPeriod}',
       (SELECT min(period) FROM jsonb_each_text(value#>'{provenance,observation,observationDates}') dates(zip,period))))
       FROM attempts WHERE value IS NOT NULL LIMIT 1)
   INTO history,latest,observed;
   SELECT jsonb_agg(to_jsonb(recent) ORDER BY recorded_at DESC) INTO events FROM (
      SELECT recorded_at,after_state->>'status' AS status,(after_state->>'overridden')::boolean AS overridden
      FROM cms_private.association_events WHERE version_id=p_version AND association_id=existing.association_id
      ORDER BY event_id DESC LIMIT 10
   ) recent;
 END IF;
 RETURN jsonb_build_object('exists',destination IS NOT NULL,'value',destination->p_column,
   'status',existing.status,'overridden',coalesce(existing.overridden,false),'issue',issue,
   'connected',connected-'definition','calculations',coalesce((SELECT jsonb_agg(item-'definition')
      FROM jsonb_array_elements(available) item),'[]'),'history',coalesce(history,'[]'),
   'events',coalesce(events,'[]'),'latest',latest,'observation',observed);
END $$;

REVOKE ALL ON FUNCTION cms_private.staff_calculation_catalog(),cms_private.staff_calculations(uuid,text,uuid,text),
 public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text),public.cms_numerical_field(uuid,text,uuid,text)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text),
 public.cms_numerical_field(uuid,text,uuid,text) TO authenticated;

CREATE FUNCTION cms_private.staff_fact_sources() RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
-- BEGIN GENERATED FACT SOURCES
 SELECT '[{"key":"acs:B23025:unemployment","card":"D001"},{"key":"cpi:SAA","card":"D002"},{"key":"acs:B23025:not_in_labor_force","card":"D003"},{"key":"acs:B08303:long_commute","card":"D004"},{"key":"acs:B25070:rent_burden","card":"D006"},{"key":"eia:GA:residential_monthly_bill","card":"D007"},{"key":"cpi:SEHG01","card":"D008"},{"key":"cpi:SEED03","card":"D009"},{"key":"cpi:SETD03","card":"D015"},{"key":"acs:B27001:uninsured","card":"D020"},{"key":"cpi:SETC01","card":"D026"},{"key":"acs:B25048:lacking_plumbing","card":"D028"},{"key":"cpi:SEMC04","card":"D029"},{"key":"acs:B25010:renter_household_size","card":"D032"},{"key":"cpi:SEHJ01","card":"D034"},{"key":"cpi:SAF11","card":"D035"},{"key":"cpi:SEEA","card":"D042"},{"key":"cpi:SS33032","card":"D043"},{"key":"acs:B08201:no_vehicle_households","card":"D044"},{"key":"cpi:SEGE","card":"D047"},{"key":"cpi:SEGB","card":"D050"},{"key":"cpi:SEFF02","card":"D053"},{"key":"cpi:SA311","card":"D054"},{"key":"acs:B17010:family_poverty","card":"D055"},{"key":"cpi:SERE01","card":"D056"},{"key":"cpi:SEHN01","card":"D058"}]'::jsonb;
-- END GENERATED FACT SOURCES
$$;

CREATE FUNCTION public.cms_fact_observation_preview(p_version uuid,p_scenario uuid,p_role text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE saved public.scenario_fact_copy; published public.scenario_fact_copy;
 source_key text; card_key text; evidence jsonb; metric jsonb; seen_at timestamptz;
 period text; citation text; warning text; sample jsonb; series text;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_role NOT IN ('general','cac') OR p_role IS NULL THEN RAISE EXCEPTION 'Unsupported scenario fact role'; END IF;
 SELECT * INTO saved FROM public.scenario_fact_copy WHERE version_id=p_version AND scenario_id=p_scenario AND fact_role=p_role;
 SELECT f.* INTO published FROM public.content_versions v
 LEFT JOIN cms_private.workspaces w USING(version_id)
 LEFT JOIN cms_private.lineage l ON l.version_id=v.version_id AND l.table_name='scenarios' AND l.draft_id=p_scenario
 JOIN public.scenario_fact_copy f ON f.version_id=CASE WHEN v.status='published' THEN v.version_id ELSE w.source_version END
   AND f.scenario_id=CASE WHEN v.status='published' THEN p_scenario ELSE l.source_id END AND f.fact_role=p_role
 WHERE v.version_id=p_version;
 IF p_role='general' THEN
   SELECT item->>'key',item->>'card' INTO source_key,card_key
   FROM jsonb_array_elements(cms_private.staff_fact_sources()) item WHERE item->>'key'=saved.semantic_key LIMIT 1;
 END IF;
 IF source_key LIKE 'acs:%' THEN
   SELECT raw,recorded_at INTO evidence,seen_at FROM (
     SELECT CASE WHEN provider='census-acs' THEN observation ELSE observation#>'{sources,census}' END AS raw, recorded_at
     FROM cms_private.provider_observations WHERE provider IN ('census-acs','simulation-numerical-v1')
   ) observed
   WHERE raw#>>'{geography,state}'='13' AND raw#>>'{geography,place}'='68516'
     AND raw#>>'{geography,name}'='Sandy Springs city, Georgia'
     AND raw->>'year' ~ '^[0-9]{4}$'
     AND raw->>'sourceUrl' = 'https://api.census.gov/data/' || (raw->>'year') || '/acs/acs5'
     AND raw->>'period' = (CASE WHEN raw->>'year' ~ '^[0-9]{4}$' THEN ((raw->>'year')::integer-4)::text || '–' || (raw->>'year') END)
     AND jsonb_typeof(raw#>ARRAY['metrics',card_key,'value'])='number'
   ORDER BY raw->>'year' DESC,recorded_at DESC LIMIT 1;
   metric:=evidence#>ARRAY['metrics',card_key];
   IF card_key='D032' AND (metric->>'value')::numeric BETWEEN 0.01 AND 20
     AND metric->>'table'=split_part(source_key,':',2) THEN
     sample:=jsonb_build_object('value',metric->'value','unit','persons','geography','Sandy Springs, Georgia','evidence',metric);
   ELSIF card_key<>'D032' AND (metric->>'value')::numeric BETWEEN 0 AND 100
     AND metric->>'table'=split_part(source_key,':',2) THEN
     sample:=jsonb_build_object('value',metric->'value','unit','percent','geography','Sandy Springs, Georgia','evidence',metric);
   END IF;
   period:=evidence->>'period'; citation:=evidence->>'sourceUrl';
 ELSIF source_key LIKE 'eia:%' THEN
   SELECT observation#>'{sources,electricity}',recorded_at INTO evidence,seen_at
   FROM cms_private.provider_observations WHERE provider='simulation-numerical-v1'
     AND observation#>>'{sources,electricity,period}' ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'
     AND jsonb_typeof(observation#>'{sources,electricity,amount}')='number'
     AND (CASE WHEN jsonb_typeof(observation#>'{sources,electricity,amount}')='number' THEN (observation#>>'{sources,electricity,amount}')::numeric END)>0
   ORDER BY observation#>>'{sources,electricity,period}' DESC,recorded_at DESC LIMIT 1;
   IF evidence IS NOT NULL THEN
     period:=evidence->>'period'; citation:='https://www.eia.gov/electricity/data/browser/';
     sample:=jsonb_build_object('value',evidence->'amount','unit','USD per month','geography','Georgia residential electricity customers','evidence',evidence);
   END IF;
 ELSIF source_key LIKE 'cpi:%' THEN
   series:='CUUR0000' || split_part(source_key,':',2);
   SELECT jsonb_build_object('series',series,'latest',a,'prior',b),o.recorded_at INTO evidence,seen_at
   FROM cms_private.provider_observations o
   CROSS JOIN LATERAL jsonb_array_elements(coalesce(o.observation#>ARRAY['observations',series],'[]')) a
   CROSS JOIN LATERAL jsonb_array_elements(coalesce(o.observation#>ARRAY['observations',series],'[]')) b
   WHERE o.provider='simulation-numerical-v1'
     AND a->>'period' ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'
     AND b->>'period'=(CASE WHEN a->>'period' ~ '^[0-9]{4}-(0[1-9]|1[0-2])$' THEN (left(a->>'period',4)::integer-1)::text || right(a->>'period',3) END)
     AND jsonb_typeof(a->'value')='number' AND jsonb_typeof(b->'value')='number'
     AND (CASE WHEN jsonb_typeof(a->'value')='number' THEN (a->>'value')::numeric END)>0
     AND (CASE WHEN jsonb_typeof(b->'value')='number' THEN (b->>'value')::numeric END)>0
   ORDER BY a->>'period' DESC,o.recorded_at DESC LIMIT 1;
   IF evidence IS NOT NULL THEN
     period:=evidence#>>'{latest,period}'; citation:='https://data.bls.gov/timeseries/' || series;
     sample:=jsonb_build_object('value',evidence#>'{latest,value}','unit','index points','geography','United States','evidence',evidence);
   END IF;
 END IF;
 IF source_key IS NULL THEN warning:='This fact has no approved observation mapping.';
 ELSIF sample IS NULL THEN warning:='A compatible observation is currently unavailable.';
 ELSE
   sample:=sample||jsonb_build_object('period',period,'citation',citation,'recorded_at',seen_at);
   warning:='Review the reporting period and evidence before using this observation in a manual editorial change.';
 END IF;
 RETURN jsonb_build_object('published_text',published.display_text,'saved_text',saved.display_text,'sample',sample,'warning',warning);
END $$;

REVOKE ALL ON FUNCTION cms_private.staff_fact_sources(), public.cms_fact_observation_preview(uuid,uuid,text)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_fact_observation_preview(uuid,uuid,text) TO authenticated;

NOTIFY pgrst,'reload schema';
COMMIT;
