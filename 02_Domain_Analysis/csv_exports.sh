# Both domain analysis scripts stage their exports before replacing saved CSVs.
start_csv_export() {
    out="$1"
    mkdir -p "$out"
    work=$(mktemp -d "$out/.export.XXXXXX")
    trap cleanup_csv_export EXIT
}

cleanup_csv_export() {
    rm -f -- "$work"/*.csv
    rmdir "$work"
}

publish_csvs() {
    local file target header row
    local -a files
    shopt -s nullglob
    files=("$work"/*.csv)
    shopt -u nullglob
    if [[ ${#files[@]} -ne $1 ]]; then
        echo "Unexpected number of CSV files. Previous results kept." >&2
        exit 1
    fi

    # Check every file has a header and data before replacing any existing CSV.
    for file in "${files[@]}"; do
        if ! { IFS= read -r header && IFS= read -r row; } < "$file"; then
            echo "Empty export: ${file##*/}. Previous results kept." >&2
            exit 1
        fi
    done

    for file in "${files[@]}"; do
        target="$out/${file##*/}"
        # Excel may lock open files. Only replace files whose contents changed.
        if ! cmp -s "$file" "$target" && ! mv "$file" "$target"; then
            echo "Could not save $target. Close it if open and rerun the script." >&2
            exit 1
        fi
    done
    echo "$out: ${#files[@]} CSV files ready."
}
