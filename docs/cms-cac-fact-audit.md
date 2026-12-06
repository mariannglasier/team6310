# CAC fact text audit and connection plan

December 6, 2026. Read-only audit of the latest published edition (edition 22,
`202b4932-a18c-4858-ad75-0b6053ffab70`) against the shared CAC registry
(`cac_service_facts`, 66 rows, all reporting year 2025). The audit itself wrote nothing. The connections it
produced were later applied to a new unpublished draft; see [Applied](#applied).

## Findings

- Edition 22 has 110 CAC fact passages across 155 scenario variants (32 library keys). None
  is connected to a data source yet (`fact_source` is empty everywhere).
- 102 passages (30 library keys) carry a registry fact ID in `semantic_key`. Every one of them
  states the same figure and year as the registry, so no published text is stale today.
- 8 passages do not carry a registry fact ID and were checked by hand:
  - D005 (4 variants): "503 tax returns" matches `vita/tax_returns_through_the_vita_program`;
    "$672,056 in combined federal and state refunds" equals federal refunds (582,083) plus
    state refunds (89,973). It combines two statistics, so it cannot connect to one fact.
  - D012 (4 variants): "$796,416.64" matches
    `financial_assistance/amount_paid_through_financial_assistance`, but the passage is
    authored text keyed `cms:…`, not a registry-linked fact.
- The hosted library does not match the November 6 pairing review (30 pairings in
  [scenario-cac-fact-pairings.md](scenario-cac-fact-pairings.md)). Hosted edition 22 has no
  CAC fact for D017, D019, D041 or D060, has CAC facts for D009, D012, D013, D027, D033 and
  D034 that the review marks unpaired, and uses a different fact for D040 and D046. The
  connection plan follows what is actually published, not the review.

## Connection plan

The table below lists 30 library keys (102 scenario variants) read from edition 22 in the
hosted database. The database is the source of truth: the scenario IDs and current text are
read again from it when connections are applied, and no data file is kept in the repository.
Each row gives the fact family to connect (`{kind:'cac', service_key, fact_key}`) and its
template. For every row, rendering the template with the registry values read on
December 6, 2026 reproduces the published text character for character, so connecting
changes no wording today. After a later edit or a new year, the passages follow the latest year.

| Draft | Fact (`service_key` / `fact_key`) | Variants | Template |
|---|---|---|---|
| D001 | `adult_education` / `total_students_in_adult_education_programs` | 4 | Building skills can be one part of preparing for the search for work. In {period}, CAC reported {display_value} total students in Adult Education programs. |
| D002 | `canopy_thrift` / `dollar_amount_of_client_credits_used_at_cac_canopy_thrift` | 4 | Clothing can be an important part of looking professional. In {period}, clients used {display_value} in credits at CAC Canopy Thrift to receive essential clothing. |
| D003 | `career_services` / `people_helped_by_career_services` | 4 | Career support connects with the effort of finding your next opportunity. In {period}, the Empowerment Center's Career Services helped {display_value} people. |
| D004 | `career_services` / `job_placements` | 4 | In {period}, the CAC reported {display_value} job placements, helping people support themselves financially. |
| D006 | `eviction_prevention` / `evictions_prevented` | 4 | Keeping housing stable is at the heart of CAC eviction prevention. In {period}, CAC reported preventing evictions for {display_value} households. |
| D007 | `eviction_prevention` / `evictions_prevented` | 4 | Utilities and rent draw on the money needed to keep a home. In {period}, CAC reported preventing evictions for {display_value} households. |
| D008 | `financial_assistance` / `amount_paid_through_financial_assistance` | 4 | Water and sewer costs share the household budget with rent and other essentials. In {period}, CAC reported {display_value} in total financial assistance to prevent homelessness. |
| D009 | `eviction_prevention` / `evictions_prevented` | 4 | Bills can start to add up and cause stress for the money needed to keep a home. In {period}, CAC reported preventing evictions for {display_value} households. |
| D010 | `financial_assistance` / `amount_paid_through_financial_assistance` | 4 | Home internet is another bill competing for the money needed to maintain a household. In {period}, CAC reported {display_value} in total financial assistance to prevent homelessness. |
| D011 | `financial_literacy_classes` / `students_enrolled_in_financial_literacy_classes` | 4 | Deciding how to handle an insurance bill is part of managing financial demands. In {period}, {display_value} students enrolled in Financial Literacy Classes. |
| D013 | `coats_for_kids` / `children_served_by_coats_for_kids` | 1 | Often, childcare costs do not end at the price for a care program. The CAC offers free coats for kids and school supply bags to help families when the costs start to add up. In {period}, Coats for Kids served {display_value} children. |
| D014 | `meals_for_kids` / `children_served_by_meals_for_kids` | 1 | Students still need meals even when they are not in school during the summer. In {period}, Meals for Kids served {display_value} children. |
| D018 | `eviction_prevention` / `evictions_prevented` | 4 | A gas bill is part of the wider pressure of keeping a home running. In {period}, CAC reported preventing evictions for {display_value} households. |
| D027 | `canopy_thrift` / `dollar_amount_of_client_credits_used_at_cac_canopy_thrift` | 4 | Canopy Thrift has a selective process to choose the items that make it to the floor, helping people gain access to higher quality items. In {period}, clients used {display_value} in Canopy Thrift credits. |
| D033 | `canopy_thrift` / `dollar_amount_of_client_credits_used_at_cac_canopy_thrift` | 4 | Canopy Thrift helps neighbors access donated clothing and household essentials. In {period}, clients used {display_value} in Canopy Thrift credits. |
| D034 | `canopy_thrift` / `dollar_amount_of_client_credits_used_at_cac_canopy_thrift` | 4 | Canopy Thrift helps neighbors access donated clothing and household essentials. In {period}, clients used {display_value} in Canopy Thrift credits. |
| D035 | `mini_market` / `pounds_of_food_available_from_the_cac_mini_market` | 4 | Replacing lost groceries brings the need for food back into the budget. In {period}, the CAC Mini-Market reported {display_value} of food available. |
| D036 | `mini_market` / `visits_to_the_cac_mini_market` | 4 | Food support can be part of finding a way to fill the next grocery basket. In {period}, there were {display_value} visits to the CAC Mini-Market. |
| D040 | `canopy_thrift` / `dollar_amount_of_client_credits_used_at_cac_canopy_thrift` | 4 | Canopy Thrift helps neighbors access donated clothing and household essentials. In {period}, clients used {display_value} in Canopy Thrift credits. |
| D042 | `tools_for_school` / `children_served_by_tools_for_school` | 1 | School supplies are the need at the center of Tools for School. In {period}, Tools for School served {display_value} children. |
| D045 | `coats_for_kids` / `children_served_by_coats_for_kids` | 1 | A warm coat is the need at the center of Coats for Kids. In {period}, Coats for Kids served {display_value} children. |
| D046 | `mini_market` / `individuals_served_by_the_cac_mini_market` | 4 | The CAC Mini-Market helps households obtain groceries, including food to prepare meals. In {period}, it served {display_value} individuals. |
| D048 | `meals_for_kids` / `children_served_by_meals_for_kids` | 1 | Meals for Kids connects with the need to plan food for Isabella. In {period}, Meals for Kids served {display_value} children. |
| D049 | `financial_literacy_classes` / `students_enrolled_in_financial_literacy_classes` | 4 | Comparing a fee with a free alternative is part of making your money stretch. In {period}, {display_value} students enrolled in Financial Literacy Classes. |
| D051 | `adult_education` / `total_students_in_adult_education_programs` | 4 | CAC Adult Education offers opportunities to develop skills. In {period}, its adult education programs served {display_value} students. |
| D053 | `holiday_food_baskets` / `households_who_received_holiday_food_baskets` | 4 | Holiday food support connects with putting a seasonal meal on the table. In {period}, {display_value} households received Holiday Food Baskets. |
| D054 | `canopy_thrift` / `dollar_amount_of_client_credits_used_at_cac_canopy_thrift` | 4 | Clothing credits are one way CAC supports access to replacement clothing. In {period}, clients used {display_value} in credits at CAC Canopy Thrift. |
| D055 | `financial_literacy_classes` / `students_enrolled_in_financial_literacy_classes` | 4 | Deciding what you can give means taking your own financial commitments into account. In {period}, {display_value} students enrolled in Financial Literacy Classes. |
| D056 | `hope_for_the_holidays` / `households_served_by_hope_for_the_holidays` | 1 | Hope for the Holidays connects with the wish to include a child in seasonal gift giving. In {period}, Hope for the Holidays served {display_value} households. |
| D059 | `financial_literacy_classes` / `students_enrolled_in_financial_literacy_classes` | 4 | Finding room for a paid outing is one of the choices involved in managing a budget. In {period}, {display_value} students enrolled in Financial Literacy Classes. |

D005 and D012 are excluded, as are scenarios with no registry-linked CAC fact.

## Applied

With the project owner's go-ahead, on December 6, 2026 the `cac_edition_facts` migration was
applied to the hosted project, a new draft was created from edition 22
(`11def934-8735-4da7-811f-ae251f4ed360`), and all 102 variants in the table above were connected.
The scenario IDs and text were read from the database at that point. The draft and connections were
written through database operations under an existing staff account, not through the CMS interface
(`fact_source` and `text_template` were set directly, with the draft revision advanced once).
Before commit, each template was checked through the hosted resolver and the publication review was
compared before and after; afterwards a rolled-back render left every text unchanged and the
review showed no blockers. The draft is unpublished, and edition 22 and the earlier published
editions were not modified. Later editions were published after this work; see
[CMS CAC facts](cms-cac-facts.md) for their status.
