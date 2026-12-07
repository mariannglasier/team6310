-- Run after installing the popup description migration on a disposable database.
BEGIN;
DO $test$
BEGIN
  ASSERT popup_private.display_description(
    'You were charged a $32 late fee. You have 2 days to respond.',-33.60
  ) = E'You were charged a $32 late fee. You have 2 days to respond.\n\nYour balance changed by -$33.60 dollars.';
  ASSERT popup_private.display_description(
    'You received USD 1,250.50 from the claim.',1250.50
  ) = E'You received USD 1,250.50 from the claim.\n\nYour balance changed by $1,250.50 dollars.';
  ASSERT popup_private.display_description(
    'The repair was quoted at 30 dollars. The appointment is tomorrow.',0
  ) = 'The repair was quoted at 30 dollars. The appointment is tomorrow.';
  ASSERT popup_private.display_description('Your schedule changed.',0) = 'Your schedule changed.';
  ASSERT popup_private.display_description('  A payment arrived  ',12) =
    E'  A payment arrived  \n\nYour balance changed by $12.00 dollars.';
  ASSERT popup_private.display_description('A charge posted.',-9999999999.99) =
    E'A charge posted.\n\nYour balance changed by -$9,999,999,999.99 dollars.';
END $test$;
ROLLBACK;
