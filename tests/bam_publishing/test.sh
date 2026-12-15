#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)
case "$(pwd -P)/" in
    "$repo/"*) echo "Run this test from a scratch directory outside the repository" >&2; exit 1 ;;
esac

scratch=$(mktemp -d "$PWD/bam-publishing.XXXXXX")
printf '@HD\tVN:1.6\tSO:coordinate\n@SQ\tSN:chr1\tLN:100\nread1\t0\tchr1\t1\t60\t4M\t*\t0\t0\tACGT\tIIII\n' > "$scratch/input.sam"
cd "$scratch"

check_case() {
    local name=$1 stop=$2 expected_ind=$3 expected_merged=$4
    shift 4
    mkdir "$name"
    (
        cd "$name"
        nextflow run "$repo/tests/bam_publishing/smoke.nf" -c "$repo/nextflow.config" -profile docker \
            -ansi-log false --max_memory '1 GB' --max_cpus 1 \
            --sam_fixture "$scratch/input.sam" --stop_at "$stop" --outdir results "$@" > run.log 2>&1 || {
                cat run.log >&2
                exit 1
            }
        for file in sample_lib.sorted.bam sample_lib.sorted.bam.bai input_lib.sorted.bam input_lib.sorted.bam.bai; do
            if [[ "$expected_ind" == yes ]]; then
                test -f "results/aligned/ind/$file"
            else
                test ! -e "results/aligned/ind/$file"
            fi
        done
        if [[ "$expected_merged" == yes ]]; then
            test -f results/aligned/merged/sample.merged.bam
        else
            test ! -e results/aligned/merged/sample.merged.bam
        fi
    )
    echo "PASS: $name"
}

check_case alignment-default alignment yes yes
check_case later-default filter no no
check_case individual alignment yes no --save_bams ind
check_case merged alignment no yes --save_bams merged
check_case all alignment yes yes --save_bams all
check_case true alignment yes yes --save_bams true
check_case false alignment no no --save_bams false
check_case none alignment no no --save_bams none
check_case later-true filter yes yes --save_bams true

mkdir invalid
(
    cd invalid
    if nextflow run "$repo/main.nf" -profile docker -ansi-log false --save_bams invalid > run.log 2>&1; then
        echo "Invalid --save_bams unexpectedly succeeded" >&2
        exit 1
    fi
    grep -F "Invalid --save_bams 'invalid'" run.log
)
echo "PASS: invalid value"
