# SPDX-License-Identifier: AGPL-3.0-only
# Candidate prices. Only a proof against the linked program can certify them.
# Preserve decimal function identifiers as strings even above 2^53.
BEGIN {
    FS = "\t"
    print "" >> slots
    print "-- SPDX-License-Identifier: AGPL-3.0-only"
    print "from RattleLanguage.Syntax use int, u16, u8"
    print "from RattleLanguage.Types use scalar, instance_of, a_const, witness_of, no_args, next_arg"
    print "from std.List use List, [], ◌∷◌"
    print "from RattleMetered.Budget.Tariff use Entry"
    print "from RattleMetered.Budget.Receipt use Request"
    print "from RattleMetered.Budget.ScopeTable use Row"
    print ""
    print "abbrev pub prices : List Entry"
    print "prices ="
}
function bad() {
    print "Invalid price candidate at row " NR > "/dev/stderr"
    failed = 1
    exit 1
}
function nat(x) { return x ~ /^(0|[1-9][0-9]*)$/ }
{
    # Fixed entries are checked against the tail, so list callers first.
    # Stable slot numbers keep other proofs independent of this order.
    i = $1
    if (!nat(i) || assigned[i]++ || !$3 || seen["f" $2 FS $3]++) bad()
    if (!nat($2) || !nat($4) || !nat($5) || !nat($NF)) bad()
    key = "  record { id = " $2 "; params = " $3
    scope[i] = key "; payload = " $NF " } ∷"
    entry = key "; steps = " $4 "; bytes = " $5 " } ∷"
    print "abbrev pub slot" i " : Entry" >> slots
    if ($6 == "fixed" || $6 == "export") {
        if (NF != 7) bad()
        print entry
        available[i] = 1
        choice = "(choose rows " fixed_count++ " tt)"
        print "slot" i " = " choice ".0" >> slots
        if ($6 == "export") {
            print "pub at" i " : At slot" i " rows" >> slots
            print "at" i " = " choice ".1" >> slots
            next
        }
        plan = "fixed " choice ".1, inl " choice ".1"
    } else {
        for (j = 7; j <= 10; j++) if (!nat($j)) bad()
        if ($6 == "linear" && NF == 11) plan = "linear"
        else if ($6 == "derived" && NF == 14 && nat($11) && ($11 in available) && $12 && $13)
            plan = "derived (target slot" $11 ") (" $12 ") (" $13 ")"
        else bad()
        varying[variable_count + 0] = entry
        choice = "(choose request.varying " variable_count++ " tt)"
        print "slot" i " = " choice ".0" >> slots
        plan = plan " " $7 " " $8 " " $9 " " $10 ", inr " choice ".1"
    }
    print "abbrev pub at" i " : Assigned request slot" i >> slots
    print "at" i " = (" plan ")" >> slots
}
END {
    if (failed || !fixed_count) exit 1
    for (i = 0; i < NR; i++) if (!(i in assigned)) bad()
    print "  []\n\nabbrev pub varying : List Entry\nvarying ="
    for (i = 0; i < variable_count; i++) print varying[i]
    print "  []\n\nabbrev pub scopes : List Row\nscopes ="
    for (i = 0; i < NR; i++) print scope[i]
    print "  []\n\nabbrev pub rows : Request"
    print "rows = record { fixed = prices; varying = varying; scopes = scopes }"
}
