BEGIN;

DROP TRIGGER protect_popup_choice ON public.choices;
DROP TRIGGER protect_popup_bill ON public.persona_expenses;
DROP FUNCTION cms_private.prevent_popup_cause_removal();

ALTER TABLE public.popup_events
  DROP CONSTRAINT popup_events_cause_choice,
  DROP CONSTRAINT popup_events_cause_bill,
  ADD CONSTRAINT popup_events_cause_choice
    FOREIGN KEY (version_id, cause_choice_id)
    REFERENCES public.choices(version_id, choice_id)
    ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  ADD CONSTRAINT popup_events_cause_bill
    FOREIGN KEY (version_id, cause_bill_expense_id)
    REFERENCES public.persona_expenses(version_id, expense_id)
    ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED;

COMMIT;
