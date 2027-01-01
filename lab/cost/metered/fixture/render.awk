# SPDX-License-Identifier: AGPL-3.0-only
# Input is a list of candidate prices, not a proof of any of them.
# Keep the decimal identifiers as strings. Many exceed 2^53.
BEGIN {
    FS = "\t"
    print "" >> slots
    print "-- SPDX-License-Identifier: AGPL-3.0-only"
    print "from RattleLanguage.Syntax use int, u16, u8"
    print "from RattleLanguage.Types use scalar, instance_of, a_const, witness_of, no_args, next_arg"
    print "from std.List use List, [], ◌∷◌"
    print ""
    print "from RattleMetered.Budget.Tariff use Entry"
    print "abbrev pub rows : List Entry"
    print "rows ="
    print ""
}
function bad() {
    print "Invalid price candidate at row " NR > "/dev/stderr"
    exit 1
}
{
    i = NR - 1
    if ($1 !~ /^[0-9]+$/ || $1 != i || !$3 || seen["f" $2 FS $3]++) bad()
    if ($2 !~ /^[0-9]+$/ || $4 !~ /^[0-9]+$/ || $5 !~ /^[0-9]+$/) bad()
    entry = "record { id = " $2 "; params = " $3 "; steps = " $4 "; bytes = " $5 " }"
    print "abbrev pub slot" i " : Entry" >> slots
    if ($6 == "fixed" || $6 == "export") {
        if (NF != 6 || variable) bad()
        print "  " entry " ∷"
        choice = "(choose rows " i " tt)"
        print "slot" i " = " choice ".0" >> slots
        if ($6 == "export") {
            print "pub at" i " : At slot" i " rows" >> slots
            print "at" i " = " choice ".1" >> slots
            next
        }
        plan = "fixed " choice ".1"
    } else {
        variable = 1
        print "slot" i " = " entry >> slots
        for (j = 7; j <= 10; j++) if ($j !~ /^[0-9]+$/) bad()
        if ($6 == "linear" && NF == 10) plan = "linear"
        else if ($6 == "derived" && NF == 13 && $11 ~ /^[0-9]+$/ && $11 < i && $12 && $13)
            plan = "derived (target slot" $11 ") (" $12 ") (" $13 ")"
        else bad()
        plan = plan " " $7 " " $8 " " $9 " " $10
    }
    print "abbrev pub at" i " : Plan rows slot" i >> slots
    print "at" i " = " plan >> slots
}
END { print "  []" }
