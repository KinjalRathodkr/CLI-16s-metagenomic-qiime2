# CLI-16s-metagenomic-qiime2
Command-line 16S rRNA amplicon metagenomics workflow using SRA Toolkit, FastQC, fastp, and QIIME 2.

## Overview
Step-by-step command-line workflow for 16S rRNA amplicon metagenomics using `sra-toolkit`, `fastqc`, `fastp`, and `QIIME 2`, demonstrated on paired-end short-beaked echidna (*Tachyglossus aculeatus*) gut microbiome reads (`SRR24576517` and `SRR24576534`)[cite: 8].

## Files in This Repository
- `Metagenomics_CLI.sh` — End-to-end shell script covering download, QC, trimming, QIIME 2 import, DADA2 denoising, taxonomic classification, and table export.


## Prerequisites
- Linux/Bash shell with Conda (`qiime2-amplicon` environment)
- `sra-toolkit` (`prefetch`, `fasterq-dump`), `fastqc`, `fastp`, `qiime`, and `biom`
- A taxonomic classifier `.qza` file compatible with your QIIME 2 version and target amplicon region

## How to Run
1. Create tab-separated `manifest.tsv` and `metadata.tsv` files and place a compatible classifier `.qza` in your working directory[cite: 8].
2. Activate your QIIME 2 environment and run the script:

```bash
conda activate qiime2-amplicon-2024.2
bash run_metagenomics_cli.sh

## Notes
Raw .fastq/.sra files, .qza/.qzv outputs, and reference databases are not included in this repository.

Adjust fastp options and DADA2 truncation lengths (--p-trunc-len-f and --p-trunc-len-r) to match your sequencing read lengths and quality profiles.
