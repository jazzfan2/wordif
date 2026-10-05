#!/bin/sh
# Name: wordif.sh
# Author: Rob Toscani
# Date: 5th October 2026
# Description: This program performs word-by-word comparison between
# two plain-text-files.
#
# It is a wrapper-script around 'diff()', and serves as an alternative
# for wdiff() (https://www.gnu.org/software/wdiff/).
#
# It can function in two modes:
# Either:
#     a. (default) one single comparison between given two text-files,
# or:
#     b. (optionally) multiple comparison of all pairs of text-files
#        with equally numbered name, shared by given two directories.
#
# The results are stored as color-marked difference-files in HTML-,
# or (optionally) PDF-format, or (optionally) sent to stdout in HTML-format.
#
# Prerequisite:
# - wkhtmltopdf (if output to PDF is desired)
#
# (The script 'shufflewords.sh' can be used to stress-test this program.)
#
#####################################################################################
#
# Copyright (C) 2026 Rob Toscani <rob_toscani@yahoo.com>
#
# wordif.sh is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# wordif.sh is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.
#
######################################################################################

# Default arguments:
args="files"

# Default deletion- and insertion-colors:
delhex="ff0000"
inshex="00ff00"

# Default behaviour in case of word breaks at end of line - do not reunite:
reunite=false

# Standard character font:
font="\"Courier New\", monospace"

# Standard character size:
size=12

# Escape < and > to prevent interpretation as HTML-tag or collision with newline marker:
esc_html="s/</\&lt;/g; s/>/\&gt;/g"

# Marker string for storing original newline positions prior to word splitting:
newlinemark='<>'

# Unique string to temporarily add to file2, forcing diff to output even if files are equal:
tempstring="$(date)"

# The HTML-tags to be pasted underneath the text:
html_coda="
</pre>
</body>
</html>"

# Standard output-directory:
outputdir="./"

# Standard output-format:
format="html_file"


# FUNCTIONS:
# ==========

options(){
# Specify options:
    while getopts "c:C:df:hoprz:" OPTION; do
        case $OPTION in
            c) if printf "$OPTARG" | grep -qE "^[0-9a-fA-F]{6}$" -; then
                   delhex="$OPTARG"
               else
                   helptext && exit 1
               fi
               ;;
            C) if printf "$OPTARG" | grep -qE "^[0-9a-fA-F]{6}$" -; then
                   inshex="$OPTARG"
               else
                   helptext && exit 1
               fi
               ;;
            d) args="directories"
               ;;
            f) if   [ $OPTARG = H ]; then font="\"Helvetica\", sans-serif"
               elif [ $OPTARG = h ]; then font="\"Helvetica Narrow\", sans-serif"
               elif [ $OPTARG = c ]; then font="\"Courier\", monospace"
               elif [ $OPTARG = n ]; then font="\"New Century Schoolbook\", serif"
               elif [ $OPTARG = p ]; then font="\"Palatino\", serif"
               elif [ $OPTARG = T ]; then font="\"Times New Roman\", serif"
               elif [ $OPTARG = t ]; then font="\"Times\", serif"
               else                       font="\"Courier New\", monospace"
               fi
               ;;
            h) helptext
               exit 0
               ;;
            o) if [ $format != "pdf_file" ]; then
                   format="html_stdout"
               fi
               ;;
            p) format="pdf_file"
               ;;
            r) reunite=true
               ;;
            z) if printf "$OPTARG" | grep -qE "^[[:digit:]]*\.?[[:digit:]]+$" -; then
                   size=$OPTARG
               else
                   helptext && exit 1
               fi
               ;;
            *) helptext
               exit 1
               ;;
        esac
    done
#  (Suggestion: an additional option could be introduced for showing 'deleted-text' in 'strikethrough' mode.)
}

helptext()
# Text printed if -h option (help) or a non-existent option has been given:
{
    while read "line"; do
        printf %s\\n "$line" >&2         # print to standard error (stderr)
    done << EOF
Usage:
|        wordif.sh   [OPTIONS]  FILE1       FILE2
|        wordif.sh -d[OPTIONS]  DIRECTORY1  DIRECTORY2
|
-h       Help (this output).
-c RGBHEX
|        Specify 'deleted-text' color by 6-digit rgb hex-value (default: ff0000 [red]).
-C RGBHEX
|        Specify 'inserted-text' color by 6-digit rgb hex-value (default: 00ff00 [green]).
-d       Specify two directories as arguments rather than two files.
|        Compare each file in directory2 to the equally unique-numbered file in directory1.
-f FONT
|        Character-font instead of default Courier New:
|        FONT  = H   Helvetica
|                h   Helvetica Narrow
|                c   Courier
|                n   New Century Schoolbook
|                p   Palatino
|                T   Times New Roman
|                t   Times
-o       Send HTML-text to stdout rather than to file.
-p       Convert HTML-text and save to PDF-file; this option overrides option -o
-r       Reunite words that are broken off at the end of a text line.
-z SIZE
|        Character size in pts as a replacement for 12 pts.
|        Also accepts values with decimal point.
EOF
}

checknumberless()
# Check on any unnumbered file names in a given directory, and if so issue a warning:
{
    if ls "$1" | grep -qv "^[0-9]\+_" ; then
        printf %s\\n "WARNING: Directory $2 contains unnumbered files that are excluded from comparison." >&2
    fi
}

numberlist()
# Print a ('horizontal') list of the leading numbers in the file names in given directory:
{
    ls "$1"           |
    grep -oE ^[0-9]+_ |
    tr '_' ' '        |
    sort -n           |
    tr -d '\n'        |
    sed 's/ $//'
}

checkrepeat()
# Detect any repeating numbers in a sorted number list, and issue a warning if found:
{
    repeatnum="$(printf "$1" |
    awk 'BEGIN { prevprint = -1 }
         { for (f = 2; f <= NF; f++)
               if ($f == $(f-1) && $f != prevprint){
                   printf ("%s ", $f)
                   prevprint = $f
               }
    }' - )"
    if [ -n "$repeatnum" ]; then
        printf %s%s  "WARNING: Number(s) $repeatnum" "found in more than one single file-name in directory $2. " >&2
        printf %s\\n "Per mentioned number, most files compare to a wrong file in directory $3." >&2
    fi
}

print_html_intro()
# Print the HTML-tags to be pasted above the text:
{
    intro="
<!DOCTYPE html>
<html>
<head>
<meta charset=\"utf8\">
<style type=\"text/css\">
pre {
  font-family: "$font";
  font-size:   "$size"pt;
  white-space: pre-wrap;
  white-space: -moz-pre-wrap;
  white-space: -pre-wrap;
  white-space: -o-pre-wrap;
  white-space: -webkit-pre-wrap;
  word-wrap:   break-word;
}
</style>
<title>$1</title>
</head>
<body>
<pre>"
    printf %s\\n "$intro"
}

non_plain()
# Detect any non-plain-text contents:
{
    if file -bL "$1" | grep -qiv "text" || file -bL "$2" | grep -qiv "text"; then
        return 0
    fi
    return 1
}

normalize()
# Standardize the text by neutralizing elements not supposed to be subject to diff-comparison:
{
    # https://stackoverflow.com/questions/27052194/how-to-replace-unicode-characters-with-ascii
    # https://thetexttool.com/blog/remove-invisible-unicode-characters
    # https://en.wikipedia.org/wiki/Whitespace_character#Unicode
    # \x-codes obtained through: echo "$(printf '\u00AD')" | hexdump -C

    # Breaking symbols are: (soft)hyphen or Unicode 2006-, 2009-, 200A-, 200B- or 200C space:
    breaksymbol="-|\xc2\xad|\xe2\x80\x86|\xe2\x80\x89|\xe2\x80\x8a|\xe2\x80\x8b|\xe2\x80\x8c"
    alnum="^	,.?/:;' ~!@#$%^&*(){}+=|_-"  # Locale-independent [:alnum:] approximation
    alpha="^0-9$alnum"                       # Locale-independent [:alpha:] approximation

    awk '{
        gsub(/\r/,           "" )     # Remove  Carriage Return
        gsub(/ *$/,          "" )     # Remove  Trailing Space(s)
        gsub(/\xef\xbb\xbf/, "" )     # Remove  Zero-Width No-Break Space U+FEFF
        gsub(/\xe2\x81\xa0/, "" )     # Remove  Zero-Width Word Joiner    U+2060
        gsub(/\xc2\xa0/,     " ")     # Replace Non-Breaking Space        U+00A0 by Space
        gsub(/\xe2\x80\xaf/, " ")     # Replace Narrow No-Break Space     U+202F by Space
        print
    }' "$1" |

    # With -r option: reunite word(s) broken within a text line:
    if [ $reunite = true ]; then
        sed -E "s/([$alpha])($breaksymbol) +([$alpha])/\1\3/g"
    else
        cat
    fi |

    awk -v reunite="$reunite" -v alnum="$alnum" '\
    BEGIN {
        prev = ""
    }
    {
        # Word broken off at end of text line:
        endbreak = "["alnum"]('"$breaksymbol"')$"

        # If present line is empty, determine whether to skip or else what to print:
        if ($0 == "") {
            # If the previous line ends with a breaking symbol and "reunite" = true ...
            # ... skip the empty line and wait for the next non-empty line:
            if (prev ~ endbreak && reunite == "true") {
                # Do nothing, wait for the next non-empty line:
            } else {
                # Print the previous line if not empty:
                if (prev != "") {
                    print prev
                    prev = ""
                }
                # Print empty line if "reunite" = false or previous line doesnt end w/ breaking symbol:
                print ""
            }
            next
        }

        # With -r option: reunite words broken off at the end of a line, otherwise dont:
        if (prev ~ endbreak && reunite == "true") {
            sub("('"$breaksymbol"')$", "", prev)
            prev = prev $0
        } else {
            if (prev != "") {
                print prev
            }
            prev = $0
        }
    }
    END {
        if (prev != "") print prev
    }'
}

cut_invisible()
# Remove invisible characters from input text-file (new empty lines wont emerge by this,
# since each character is supposed to be part of a word):
{
    awk '{
        gsub(/\xc2\xad/,     "")      # Remove Soft Hyphen               U+00AD
        gsub(/\xe2\x80\x86/, "")      # "      Six-per-Em Space          U+2006
        gsub(/\xe2\x80\x89/, "")      # "      Thin Space                U+2009
        gsub(/\xe2\x80\x8a/, "")      # "      Hair Space                U+200A
        gsub(/\xe2\x80\x8b/, "")      # "      Zero-Width Space          U+200B
        gsub(/\xe2\x80\x8c/, "")      # "      Zero-Width Non-Joiner     U+200C
        gsub(/\xef\xbb\xbf/, "")      # "      Zero-Width No-Break Space U+FEFF
        gsub(/\xe2\x81\xa0/, "")      # "      Zero-Width Word Joiner    U+2060
        print
    }' "$1"
}

store_newlines()
# Preserve all newlines by markers, in correspondence with original placement within word sequence:
{
    awk -v newlinemark=$newlinemark '\
    {
        if ($0 ~ /^$/){
           printf (newlinemark)       # If the line is empty, print a newline marker
           next
        }
        qty = NF                      # Else count the number of words in the text line
        if ($0 ~ /^ /)                # If line starts with space(s) (word is "empty"), increment by 1
            qty += 1
        gsub(/[^	]/, "")           # Remove all characters except tabs
        qty += length                 # Count number of tabs, and add to total number of words
        for (i = 1; i <= qty; i++){   # Iterate through the word count per line
            if (i == 1)               # Only at 1st word or tab position, at the beginning of the line ...
                printf (newlinemark)  # ... print a newline marker
            print ""                  # At all word or tab positions: print an empty string
        }
    }' "$1"
}

split_words()
# Place all words and tabs on a separate line, preserving space(s) after each word and tab:
{
    # Insert a newline before each group of non-space/-tab characters (= word), and before each tab:
    # https://unix.stackexchange.com/questions/140763/replace-n-by-a-newline-in-sed-portably
    sed -E 's/([^ 	]+)/\
\1/g; s/	/\
	/g' | grep -v "^$"              # Remove empty lines to exclude them from diff-comparison
}

insert_newlines()
# Re-insert newline markers before the corresponding 1st words, and empty strings before the other words:
{
    awk -v newlines1="$tempdir/newlines1_temp.txt" -v newlines2="$tempdir/newlines2_temp.txt" '\
    BEGIN {
        while (getline < newlines1)
            mk1[++i] = $0
        close(newlines1)
        while (getline < newlines2)
            mk2[++j] = $0
        close(newlines2)
        i = j = 0
    }
    {
        prefix = substr($0, 1, 1)
        word   = substr($0, 2)
        if (prefix == " "){
            print prefix mk1[++i] word
            ++j
        }
        else if (prefix == "-")
            print prefix mk1[++i] word
        else if (prefix == "+")
            print prefix mk2[++j] word
    }' "$1"
}

convert_tags()
# Replace '-' and '+' line tags by red and green html-color group tags, and remove leading space:
{
    awk -v delstart="$delete_start" -v insstart="$insert_start" -v end="$end" -v sign="xx" '
    {
        if (substr($0, 1, 1) == sign)
            qty += 1
        else{
            groups[++i, 0] = qty
            groups[  i, 1] = sign
            qty = 1
            sign = substr($0, 1, 1)
        }
        words[++j] = $0
    }
    END {
        groups[++i, 0] = qty
        groups[  i, 1] = sign
        j = 0
        for (k = 2; k <= i; k++){
            qty   = groups[k, 0]
            sign  = groups[k, 1]
            for (p = 1; p <= qty; p++){
                word = words[++j]
                if (sign == " " || (p > 1 && p < qty))
                    print substr(word, 2)
                else if (p == 1){
                    gsub(/^-/, delstart, word)
                    gsub(/^\+/, insstart, word)
                    if (qty == 1)
                        print word end
                    else
                        print word
                }
                else
                    print substr(word, 2) end
            }
        }
    }' "$1"
}

join_words()
# Place all words on the same line again, and restore original newlines:
{
    # Regex-group containing any html color-tag, as a string variable:
    taggroup="($delete_start|$insert_start|$end)"

    # Put all words (and trailings spaces) on same line:
    cat $1 | tr -d '\n' |

    # Restore original newlines by replacing the markers:
    awk -v newlinemark=$newlinemark '{ gsub(newlinemark, "\n"); print }' - |

    # Add missing space in case of differences if one word is at line end, and remove tempstring:
    sed -E 's_([^	> ])'"$taggroup""$taggroup"'?([^	< ])_\1 \2\3\4_g
            s/'"$tempstring"'//'
}

make_diff()
# Perform text comparison between two text files, and generate color-marked difference-file:
{
    # Preprocessing steps:
    sed "$esc_html" "$1" | normalize - | cut_invisible - >| "$tempdir"/normalized1_temp.txt
    sed "$esc_html" "$2" | normalize - | cut_invisible - >| "$tempdir"/normalized2_temp.txt

    store_newlines "$tempdir"/normalized1_temp.txt       >| "$tempdir"/newlines1_temp.txt
    store_newlines "$tempdir"/normalized2_temp.txt       >| "$tempdir"/newlines2_temp.txt

    split_words <  "$tempdir"/normalized1_temp.txt       >| "$tempdir"/file1_temp.txt
    split_words <  "$tempdir"/normalized2_temp.txt       >| "$tempdir"/file2_temp.txt

    # Force diff -U to also output in case of no difference:
    printf %s\\n " $tempstring" >> "$tempdir"/file2_temp.txt

    # Do the actual 'diff -U'-operation, followed by the postprocessing steps:
    diff -b -U 100000000 "$tempdir/file1_temp.txt" "$tempdir/file2_temp.txt" |
    tail -n +4 >| "$tempdir"/diff_temp.txt

    insert_newlines "$tempdir"/diff_temp.txt |
    convert_tags -   |
    join_words -
}

output()
# Save HTML-text-stream to file, convert to PDF-file (option -p), or catenate to stdout (option -o):
{
    file="$1"
    NUMBER="$2"
    if [ $format = "html_file" ]; then
        cat "$file" >| "$outputdir"/"$(date +"%Y%m%d_%H%M%S")_diff_$NUMBER.html"
    elif [ $format = "pdf_file" ]; then
        wkhtmltopdf "$file" "$outputdir"/"$(date +"%Y%m%d_%H%M%S")_diff_$NUMBER.pdf" 2>/dev/null
    elif [ $format = "html_stdout" ]; then
        cat "$file"   # Could be piped to e.g. 'bcat()' or any other "pipe2browser" program
    fi
}

rm_tempdir()
# Remove temporary directory:
{
    \rm -rf "$tempdir"
}


# MAIN FUNCTION:
# ==============

# Execute the options:
options "$@"
shift $(( OPTIND - 1 ))

[ $# -lt 2 ] && printf %s\\n "ERROR: Not enough arguments given" >&2 && exit 1

# Create directory for the temporary files:
if [ -d /tmp/ramdisk/ ]; then
    location="/tmp/ramdisk"
elif [ -d /dev/shm/ ]; then
    location="/dev/shm"
else
    location="."
fi
tempdir="$location/temp_$(date | tr ' ' '_')"
mkdir "$tempdir"

trap "rm_tempdir; exit 1" INT PIPE

# The HTML deletion- and insertion-tags:
delete_start="<span style=\"font-weight:bold;color:#$delhex;\">"
insert_start="<span style=\"font-weight:bold;color:#$inshex;\">"
end="</span>"

counter=0

if [ $args = "directories" ]; then

    # Check if given directories exist:
    ([ ! -d "$1" ] || [ ! -d "$2" ]) && printf %s\\n "ERROR: Specify existing directories." >&2 &&
    rm_tempdir && exit 1

    # Create the ./diff/-directory, unless it already exists:
    [ ! -d ./diff ] && mkdir ./diff
    outputdir="./diff"

    # Create a list of files and symlinks within either input directory:
    list1="$(find "$1" -maxdepth 1 -type f ; find "$1" -maxdepth 1 -type l)"
    list2="$(find "$2" -maxdepth 1 -type f ; find "$2" -maxdepth 1 -type l)"

    # Check on any unnumbered file names in either directory, and if so issue a warning:
    checknumberless "$1" 1
    checknumberless "$2" 2

    # Create a list with all <NUMBER> values for each of the two directories:
    numbers1="$(numberlist "$1")"
    numbers2="$(numberlist "$2")"

    # Check if the <NUMBER>-lists contain any repetitions, and if so issue a warning:
    checkrepeat "$numbers1" 1 2
    checkrepeat "$numbers2" 2 1

    # Determine the maximum <NUMBER> value appearing in any of the sorted lists:
    max1=$(printf "$numbers1" | awk '{ print $NF }')
    max2=$(printf "$numbers2" | awk '{ print $NF }')
    [ $max1 -gt $max2 ] && max=$max1 || max=$max2

    # While incrementing from 0 to max value, call make_diff() function on each appropriate file pair:
    NUMBER=0
    while [ "$NUMBER" -le "$max" ]; do

        # Derive both file names from directory listings and <NUMBER>:
        if printf %s\\n "$numbers1" "$numbers2" | grep -q "\<$NUMBER\>"; then
            file1="$(printf "$list1" | grep -m 1 "\/"$NUMBER"_[^/]*$")"
            file2="$(printf "$list2" | grep -m 1 "\/"$NUMBER"_[^/]*$")"
        else
            NUMBER=$(( $NUMBER + 1 )) && continue
        fi

        # Issue warning and skip if <NUMBER> appears in one directory only, or file is not plain-text:
        if [ -z "$file1" ] || [ -z "$file2" ]; then
            if [ -n "$file1" ]; then
                printf %s\\n "WARNING: Number $NUMBER appears in directory 1 only, not in directory 2." >&2
            elif [ -n "$file2" ]; then
                printf %s\\n "WARNING: Number $NUMBER appears in directory 2 only, not in directory 1." >&2
            fi
            NUMBER=$(( $NUMBER + 1 )) && continue
        elif non_plain "$file1" "$file2"; then
            printf %s\\n "WARNING: Other than plain text in $1 and/or $2, skipping..." >&2
            NUMBER=$(( $NUMBER + 1 )) && continue
        fi

        # Prefix first (option -o) or each comparison (otherwise) by an html-intro including header:
        counter=$(( $counter + 1 ))
        ( if ([ $counter = 1 ] || [ $format != "html_stdout" ]); then
             print_html_intro "$file2"
        fi

        # Generate diff output:
        make_diff "$file1" "$file2"

        # Postfix each comparison by a separation line (option -o) or html-coda (otherwise):
        if [ $format = "html_stdout" ]; then
            printf \\n%s\\n "<hr>"
        else
            printf %s\\n "$html_coda"
        fi ) |

       # Send comparison result to output:
        output - $NUMBER

        NUMBER=$(( $NUMBER + 1 ))
    done

    # Finish off with an html-coda (option -o) or a notification where to find results (otherwise):
    if [ $format = "html_stdout" ]; then
        printf %s\\n "$html_coda"
    else
        printf %s\\n "READY! - Please find all results in $(pwd)/diff/" >&2
    fi

else
    # In case of files instead of directories as arguments:
    if [ -f "$1" ] && [ -f "$2" ]; then
        print_html_intro "$2"
        make_diff "$1" "$2"
        printf %s\\n "$html_coda"
    else
        printf %s\\n "ERROR: Specify existing files and no directories" >&2
        rm_tempdir
        exit 1
    fi | output -
fi

rm_tempdir
