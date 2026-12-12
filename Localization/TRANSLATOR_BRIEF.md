# Translator brief: Counted

Counted is an iPhone app for tipped workers (servers, bartenders, hairdressers, nail technicians, drivers).
At the end of a shift ("close out") the worker enters card tips, cash tips, tip-out (money handed to the bar,
hosts or kitchen), hours and wage. The app shows take-home tips and pay per hour by week and month, and builds
a year-end tip report for tax. Pro adds the report export, several jobs, insights, goal, widget and iCloud sync.
Everything stays on the phone; there is no account. US-first, but used elsewhere.

## Voice
Friendly, plain, short. Practical, like a tool for someone who is tired after a shift. No hype, no exclamation
marks (except where the English has one). Use the words working servers and bartenders use in your country
(for "tip-out" use the local term for sharing tips with colleagues, or a short plain explanation).
Address: de/da/nb/sv/nl/es/it: informal (du, du, du, du, je, tú, tu) · fr: vous · fi: sinä (omit the pronoun
where natural) · pt-BR: você (or omit) · ja: polite です/ます · ko: polite 해요체 · vi: neutral, "bạn".

## Rules
- Do not translate "Counted" or "Pro" (keep "Counted Pro").
- Keep `%@` and `%lld` placeholders exactly, once each. If grammar needs another order use positional markers
  (`%2$@ ... %1$@`). Keep `·`, `×` and `…`.
- Tab names (Week, Month, Insights, Year) must be 12 characters or fewer.
- Keep "W-2", "1099" and "Form 4137" as written in the US tax note. The note must stay accurate: totals are the
  user's own entries and the app gives no tax advice.
- The paywall footnote and "Restore purchases" should follow Apple's own wording in your language.
- Short labels stay short (buttons, chips, keypad keys such as "Next" and "Done").
- Strings that are all capitals on screen (captions) are translated in normal case; the app uppercases them.

## Files
Read `Localization/source.json`: `{"strings": [{"id","key","en","note","format"}]}`. The `note` says where a text
appears. Write `Localization/delta_by_id/<code>.json`: an object `{"<id>": "translation"}` with EVERY id once.
Then run `python3 Tools/l10n.py apply <code>` followed by `python3 Tools/l10n.py check <code>` and fix every error
(placeholders must match the English).
