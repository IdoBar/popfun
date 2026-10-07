# Changelog

## v1.0.6 - 2026-10-07

- Added independently optional site-level QUAL, minimum DP, and maximum DP thresholds; set a threshold to `null` to disable it.
- Added optional minimum minor allele frequency (`--filter_min_maf`), minimum minor allele count (`--filter_min_mac`), and maximum missing-genotype fraction (`--filter_f_missing`) filters.
- Added `--filter_monomorphic` to control whether retained sites must contain both reference and alternate genotypes.
- Made individual genotype DP and GQ masking independently optional with `--filter_ind_dp` and `--filter_ind_gq`; either can be set to `null` to disable that criterion.
- Recalculate INFO annotations after genotype masking before applying site-level filters.
- Added nf-metro workflow diagram source files for the workflow overview and parallel implementation.

## v1.0.5 - 2026-09-20

- Added minibwa 0.7 as an alternative aligner with native indexing and mapping support via `--aligner minibwa`.
- Added `--minibwa_index` and `--minibwa_args`; minibwa indexes are not compatible with BWA-mem2 indexes.
- Fixed the GATK error-estimation process input contract so `--error_estimate --error_estimate_caller gatk` wires correctly.
- Upgraded Fastp to 1.3.7, Trimmomatic to 0.41, GATK4 to 4.7.0.0, IQ-TREE to 3.1.3, Samtools to 1.24, and BCFtools to 1.24.
- Updated the POPGEN container to provide IQ-TREE 3 through the `iqtree3` executable.
- Synchronized MultiQC and README software-version reporting, including Sourmash 4.9.4 and KAT 2.4.2.

## v1.0.4 - 2026-06-19

- Added experimental k-mer analysis branch (`--kmer_analysis`): per-sample sourmash sketching/comparison and KAT hist/GCP analyses, with results included in MultiQC.
- Added `--kmer` parameter to set k-mer size for both sourmash and KAT (default: 31).
- Fixed KAT exit-134 post-output abort by gracefully handling late matplotlib crashes.
- Added sourmash sample-level signature naming to produce clean labels in MultiQC compare heatmap.
- MultiQC now always runs as the final step regardless of `--stop_at` value.
- Removed `multiqc` as a valid `--stop_at` option; added `popgen` as the new terminal stage.
- Changed default `--stop_at` from `multiqc` to `filter`.
- Fixed duplicate sample rows in MultiQC summary table caused by MarkDuplicates `.metrics` filename suffix.
- Added sourmash native module to MultiQC report ordering.

## v1.0.2 - 2026-05-23

- Updated MultiQC from 1.33 to 1.35 across process container, conda pin, and software versions reporting tables.
- Published a Zenodo archival DOI for PopFun: `10.5281/zenodo.20345437`.

## v1.0.1 - 2026-05-22

- Added support for saving generated BAM and BAI outputs.
- Added support for BAM inputs when starting the workflow at the `call` stage.
- Moved bundled test datasets and reference assets out of the GitHub repository and into Zenodo.
- Updated the results directory structure.
- Preserved filtered VCF outputs for each caller.
- Changed the default Freebayes region splitter to `coverage`, with `mosdepth` as the default backend.
