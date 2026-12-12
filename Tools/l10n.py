#!/usr/bin/env python3
"""Translation pipeline for Counted.

  python3 Tools/l10n.py extract          # read the compiler's .stringsdata -> Localization/source.json
  python3 Tools/l10n.py check [codes...] # validate Localization/translations/<code>.json
  python3 Tools/l10n.py merge            # validate everything and write App/Localizable.xcstrings

Build first with SWIFT_EMIT_LOC_STRINGS=YES (set in project.yml) and
-derivedDataPath build/dd. Translation files are {"<English text>": "translation"}. `delta` lists what is missing; translators write
Localization/delta_by_id/<code>.json ({"<id>": text}) and `apply` folds them in.
"""
import glob, json, re, sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DERIVED = ROOT / "build/dd/Build/Intermediates.noindex"
SOURCE = ROOT / "Localization/source.json"
TRANSLATIONS = ROOT / "Localization/translations"
CATALOG = ROOT / "App/Localizable.xcstrings"
LANGS = ["es", "pt-BR", "fr", "de", "it", "nl", "sv", "da", "nb", "fi", "ja", "ko", "vi"]

SKIP = {"", " ", "%lld", "%@", "%lld/%lld", "%@ · %@", "Counted", "0", "Day", "Tips"}
# Texts that only exist in Info.plist (not found by the compiler): none yet.
PLIST = {}
EXTRA = {}
KEEP_ENGLISH = {"Pro", "Counted Pro"}
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(@|lld|d|f)")

NOTES = {
    "Week": "Tab name. At most 12 characters.", "Month": "Tab name. At most 12 characters.",
    "Insights": "Tab name and screen title. At most 12 characters.", "Year": "Tab name. At most 12 characters.",
    "Tips take-home": "Caption on the big card: tips the worker keeps after tip-out. Short; shown in capitals.",
    "Close out": "Title of the screen where a worker enters the tips of a finished shift (to 'close out' a shift at a restaurant). Short.",
    "Close out a shift": "Accessibility label of the round + button. Verb phrase.",
    "Card tips": "Tips paid by credit card.", "Cash tips": "Tips paid in cash.",
    "Total sales": "Form label: the total sales the worker rang in during the shift. Tip-out is often a percent of it.",
    "Tip-out": "Money a server hands to the bar, hosts or kitchen from their tips. Use the term restaurant workers use.",
    "Hours worked": "Form label.", "Hourly wage": "Form label: base pay per hour before tips.",
    "Optional": "Placeholder in an empty optional amount field.",
    "Lunch": "Shift type.", "Dinner": "Shift type.", "Other": "Shift type.",
    "Shift": "Accessibility label of the Lunch/Dinner/Other picker.",
    "Position": "Role worked at a job, e.g. server or bartender.", "Positions": "Section heading in the job form.",
    "Server, Bartender, Host": "Placeholder: example roles, comma separated.",
    "Optional. Separate roles with commas; you pick one when you close out a shift.": "Footer under the positions field.",
    "None": "Picker value: nothing chosen.",
    "Next": "Keypad key: go to the next field. Very short.", "Done": "Keypad key and toolbar button. Very short.",
    "Save shift": "Button.", "Save": "Button.", "Cancel": "Button.", "Delete": "Button.", "Delete shift": "Button.", "Delete this shift?": "Confirmation title.",
    "Edit shift": "Screen title.", "Date": "Form label.", "Job": "Form label: the workplace.",
    "Note (optional)": "Placeholder of a notes field.",
    "%@ / hr incl. wage · %@ h": "Line under the big amount. First %@ is money per hour, second is hours worked. 'incl. wage' means including the base hourly wage. 'h' = hours.",
    "%@ h": "Hours, e.g. '6.5 h'.",
    "Shifts: %lld": "Number of shifts in the period, e.g. 'Shifts: 5'.",
    "%@ of total sales for this job. Change the amount to override it.": "Hint under the tip-out field. %@ is a percentage such as 3%, already formatted.",
    "%@ of tips for this job. Change the amount to override it.": "Hint under the tip-out field. %@ is a percentage such as 10%, already formatted.",
    "%@ a shift for this job. Change the amount to override it.": "Hint under the tip-out field. %@ is an amount of money.",
    "Nothing logged yet": "Empty state title.", "Tap the orange + after your next shift.": "Empty state hint. 'orange +' is the round button.",
    "No shifts in this period": "Empty state title.", "Use the arrows to look at another period.": "Empty state hint.",
    "Previous week": "Accessibility label.", "Next week": "Accessibility label.", "Previous month": "Accessibility label.", "Next month": "Accessibility label.",
    "Previous year": "Accessibility label.", "Next year": "Accessibility label.", "Settings": "Accessibility label and title.",
    "Monthly goal": "Label.", "%@ of %@": "Progress, e.g. '$1,200 of $3,600'.", "Tips by day": "Accessibility label of a chart.",
    "Best shift · last 90 days": "Caption on the Insights card; shown in capitals.",
    "%@ %@": "A weekday name and a shift type, e.g. 'Saturday Dinner'.",
    "Averages %@ a shift, about %@× your %@ %@ (%@).": "Insights sentence. 1st: money, 2nd: a multiplier like 2.2, 3rd: a weekday, 4th: a shift type, 5th: money. Example: 'Averages $264 a shift, about 2.2× your Tuesday lunch ($118).' Reorder with %1$@ if needed.",
    "Averages %@ a shift over %lld shifts.": "Insights sentence. 1st money, 2nd a count.",
    "Average tips by weekday": "Card heading; shown in capitals.",
    "Not enough shifts yet": "Empty state title.", "Insights appear after you have logged a few shifts in the last 90 days.": "Empty state hint.",
    "Goal this month": "Row label.", "So far": "Row label: amount earned so far this month.", "On pace for": "Row label: projected month-end amount.",
    "Set a monthly goal to see your pace.": "Hint.", "Set goal": "Button.",
    "Find your best shifts": "Locked screen title.",
    "Counted Pro looks at your last 90 days and shows which weekday and shift earn the most, and whether you are on pace for your monthly goal.": "Locked screen text.",
    "See Counted Pro": "Button. Keep 'Counted Pro'.",
    "Tips for %@": "Screen title; %@ is a year such as 2026.", "No shifts in %@": "Empty state title; %@ is a year.",
    "Your year-end tip report builds itself from the shifts you log.": "Empty state hint.",
    "Cash tips ": "Row.", "Tip-outs paid": "Row label: total tip-out given in the year.", "Net tips": "Row label: tips after tip-out.",
    "By job": "Card heading; shown in capitals.",
    "Totals come from the shifts you logged. Check them against your W-2, 1099 and Form 4137 before you file. This is not tax advice.": "US tax note. Keep 'W-2', '1099' and 'Form 4137' as written. Must stay accurate: totals are the user's own entries, and the app gives no tax advice.",
    "Export PDF": "Button.", "Export CSV": "Button.", "Export PDF and CSV · Pro": "Button; the person needs Pro.",
    "Close": "Button.", "Counted Pro": "Heading. Keep 'Counted Pro'.", "Counted Pro is active": "Status. Keep 'Counted Pro'.", "Pro is active": "Status.",
    "Tax time shouldn't be a guessing game": "Paywall headline. Friendly; for people who earn tips and need to know their yearly total for tax.",
    "Year-end tip report as PDF and CSV": "Paywall bullet.",
    "Several jobs and positions, each with its own tip-out": "Paywall bullet.",
    "Best shifts and weekday averages": "Paywall bullet.", "Monthly goal and pace": "Paywall bullet.",
    "Lock-screen widget": "Paywall bullet.", "iCloud sync between your devices": "Paywall bullet.", "Import shifts from a CSV file": "Paywall bullet.",
    "Yearly": "Subscription length name.", "Monthly": "Subscription length name.", "%@ per month": "Under a yearly price: %@ is a price like '$1.50'.",
    "Cancel anytime": "Under the monthly price.", "Continue": "Purchase button.", "Please wait…": "Button while a purchase is running.",
    "Payment is charged to your Apple ID. The subscription renews automatically at the price shown unless you cancel at least 24 hours before the period ends. Manage or cancel it in your Apple ID settings.": "Legal subscription footnote on the paywall. Follow Apple's usual wording in your language; must stay accurate.",
    "Restore": "Button.", "Terms": "Link.", "Privacy": "Link.", "Terms of use": "Link.", "Privacy policy": "Link.",
    "Jobs": "Settings section heading.", "No wage": "Shown for a job without an hourly wage.", "%@/hr": "Money per hour, e.g. '$5.00/hr'.",
    "Add a job": "Button.", "Add a job · Pro": "Button; needs Pro.", "New job": "Screen title.", "Edit job": "Screen title.",
    "Name, e.g. Blue Door Bistro": "Placeholder; keep the example restaurant name.",
    "Percent of sales": "Tip-out type: a percent of total sales.", "Percent of tips": "Tip-out type: a percent of tips.", "Fixed": "Tip-out type: a fixed amount per shift.",
    "Amount per shift": "Form label.", "Percent": "Form label.",
    "What you hand to the bar, hosts or kitchen. Counted fills it in for you when you close out.": "Footer under tip-out settings.",
    "Daily reminder": "Setting.", "Time": "Setting.", "Data": "Settings section heading.",
    "Import shifts from CSV": "Button.", "Import shifts from CSV · Pro": "Button; needs Pro.",
    "Delete all data": "Destructive button.", "Delete everything": "Destructive confirmation button.",
    "Delete all shifts and jobs from this iPhone?": "Confirmation title.",
    "iCloud sync": "Toggle.", "Your shifts are too many to sync with iCloud. They are still saved on this iPhone.": "Warning note.",
    "Manage subscription": "Button.", "Restore purchases": "Button; Apple's standard wording.", "Counted Pro ": "Heading.",
    "Counted keeps your shifts on this iPhone. It does not give tax advice: check your totals against your tax forms.": "Footer in Settings.",
    "That file could not be read.": "Error message.", "No shifts were imported. The file needs a date column.": "Message.",
    "Shifts imported: %lld": "Message; a count.", "Skipped: %lld": "Message; a count of skipped rows.",
    "Prices could not be loaded. Check your connection and try again.": "Error message.",
    "The purchase did not go through.": "Error message.", "The purchase could not be verified.": "Error message.",
    "The purchase is waiting for approval.": "Message (Ask to Buy).", "No purchases were found to restore.": "Message.", "Purchases could not be restored.": "Error message.",
    "Close out your shift": "Notification title.", "Log tonight's tips while you still remember them.": "Notification body. Friendly.",
    "This week": "Widget heading.", "This month": "Widget heading.", "This week: %@": "Widget text (inline, short). %@ is money.", "Week": "Widget/tab word.", "Month": "Widget/tab word.",
    "Goal %@": "Widget: monthly goal amount.", "%@ / hr": "Money per hour, e.g. '$33.60 / hr'.",
    "Unlock the widget in the app": "Widget text when the person has no Pro. Short.",
    "Tips this week": "Widget name.", "Your take-home tips this week and this month.": "Widget description.",
    "Delete…": "Button.",
}

def collect():
    keys = {}
    for f in glob.glob(str(DERIVED / "Counted.build/**/*.stringsdata"), recursive=True) + glob.glob(str(DERIVED / "CountedWidgets.build/**/*.stringsdata"), recursive=True):
        for table, items in json.load(open(f))["tables"].items():
            if table == "Localizable":
                for item in items: keys.setdefault(item["key"], set()).add(Path(f).stem)
    return keys

def extract():
    keys = collect()
    if not keys: sys.exit("No .stringsdata: build with -derivedDataPath build/dd first.")
    for k in EXTRA: keys.setdefault(k, {"Info.plist"})
    strings = []
    for k, files in sorted(keys.items()):
        if k in SKIP: continue
        note = NOTES.get(k) or EXTRA.get(k) or "Screens: " + ", ".join(sorted(files)) + "."
        strings.append({"id": str(len(strings)), "key": k, "en": k, "note": note, "format": "%" in k})
    SOURCE.parent.mkdir(exist_ok=True)
    SOURCE.write_text(json.dumps({"strings": strings}, ensure_ascii=False, indent=1))
    print(f"{len(strings)} strings -> {SOURCE.relative_to(ROOT)}")
    have = set()
    for p in TRANSLATIONS.glob("*.json"): have |= set(json.loads(p.read_text()))
    new = [dict(s, id=str(i)) for i, s in enumerate(x for x in strings if x["key"] not in have)]
    (ROOT / "Localization/delta.json").write_text(json.dumps({"strings": new}, ensure_ascii=False, indent=1))
    print(f"{len(new)} not translated yet -> Localization/delta.json")

def apply(langs):
    delta = {s["id"]: s for s in json.loads((ROOT / "Localization/delta.json").read_text())["strings"]}
    for lang in langs:
        path = TRANSLATIONS / f"{lang}.json"
        data = json.loads(path.read_text()) if path.exists() else {}
        got = json.loads((ROOT / f"Localization/delta_by_id/{lang}.json").read_text())
        for i, s in delta.items():
            if i in got: data[s["key"]] = got[i]
        path.write_text(json.dumps(data, ensure_ascii=False, indent=1))

def placeholders(t): return Counter(PLACEHOLDER.findall(t))

def check(lang, strings):
    path = TRANSLATIONS / f"{lang}.json"
    if lang not in LANGS: return [f"{lang}: not one of {LANGS}"], []
    if not path.exists(): return [f"{lang}: file missing"], []
    try: data = json.loads(path.read_text())
    except Exception as e: return [f"{lang}: invalid JSON ({e})"], []
    errors, warnings = [], []
    for s in strings:
        v = data.get(s["key"])
        if v is None: errors.append(f"{lang}: missing {s['key'][:50]!r}"); continue
        if not isinstance(v, str) or not v.strip(): errors.append(f"{lang}: empty {s['key'][:40]!r}"); continue
        if placeholders(v) != placeholders(s["en"]):
            errors.append(f"{lang}: placeholders differ in {s['key'][:40]!r}: {v!r}")
        if v != v.strip(): warnings.append(f"{lang}: stray whitespace in {s['key'][:40]!r}")
        if s["key"] in {"Week", "Month", "Insights", "Year"} and len(v) > 12:
            warnings.append(f"{lang}: tab name long: {v!r}")
        if v == s["en"] and len(s["en"]) > 14 and s["key"] not in KEEP_ENGLISH:
            warnings.append(f"{lang}: unchanged from English: {s['key'][:40]!r}")
    return errors, warnings

def merge(langs):
    strings = json.loads(SOURCE.read_text())["strings"]
    bad = 0
    for lang in langs:
        e, w = check(lang, strings); bad += len(e)
        print(f"{lang}: {len(e)} errors, {len(w)} warnings")
        for line in e[:30]: print("  ERROR", line)
        for line in w[:10]: print("  warn ", line)
    if bad: sys.exit("Fix the errors first.")
    cat = {"sourceLanguage": "en", "version": "1.0", "strings": {}}
    for s in strings:
        entry = {"extractionState": "manual", "comment": s["note"], "localizations": {}}
        cat["strings"][s["key"]] = entry
    for lang in langs:
        data = json.loads((TRANSLATIONS / f"{lang}.json").read_text())
        for s in strings:
            cat["strings"][s["key"]]["localizations"][lang] = {"stringUnit": {"state": "translated", "value": data[s["key"]]}}
    plist = {"sourceLanguage": "en", "version": "1.0", "strings": {}}
    for name, text in PLIST.items():
        entry = {"extractionState": "manual", "localizations": {"en": {"stringUnit": {"state": "translated", "value": text}}}}
        for lang in langs:
            data = json.loads((TRANSLATIONS / f"{lang}.json").read_text())
            entry["localizations"][lang] = {"stringUnit": {"state": "translated", "value": data[text]}}
        plist["strings"][name] = entry
        cat["strings"].pop(text, None)
    (ROOT / "App/InfoPlist.xcstrings").write_text(json.dumps(plist, ensure_ascii=False, indent=2, sort_keys=True))
    CATALOG.write_text(json.dumps(cat, ensure_ascii=False, indent=2, sort_keys=True))
    print(f"Wrote {CATALOG.relative_to(ROOT)} with {len(langs)} languages")

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    rest = sys.argv[2:]
    if cmd == "extract": extract()
    elif cmd == "check":
        strings = json.loads(SOURCE.read_text())["strings"]
        fail = False
        for l in rest or LANGS:
            e, w = check(l, strings); fail |= bool(e)
            print(f"{l}: {len(e)} errors, {len(w)} warnings"); [print("  ", x) for x in e[:30] + w[:10]]
        sys.exit(1 if fail else 0)
    elif cmd == "apply":
        apply(rest or LANGS)
    elif cmd == "merge": merge(sorted(p.stem for p in TRANSLATIONS.glob("*.json")))
    else: sys.exit(__doc__)
