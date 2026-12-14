#!/usr/bin/env bash
set -euo pipefail

# 1. Install system tools (run once if not already installed)
# sudo apt update && sudo apt install -y sra-toolkit fastqc multiqc fastp wget

# Set working directory and sample IDs (Female: SRR24576517, Male: SRR24576534)
WORKDIR="${PWD}/metagenomics_cli_run"
mkdir -p "${WORKDIR}/Female" "${WORKDIR}/Male" "${WORKDIR}/qc_raw" "${WORKDIR}/qc_trimmed" "${WORKDIR}/trimmed_reads"

# 2. Download and split SRA reads
prefetch SRR24576517 -O "${WORKDIR}/Female"
fasterq-dump "${WORKDIR}/Female/SRR24576517" -O "${WORKDIR}/Female"

prefetch SRR24576534 -O "${WORKDIR}/Male"
fasterq-dump "${WORKDIR}/Male/SRR24576534" -O "${WORKDIR}/Male"

# 3. Raw read quality control
fastqc "${WORKDIR}/Female/"*.fastq "${WORKDIR}/Male/"*.fastq -o "${WORKDIR}/qc_raw"

# 4. Adapter/quality trimming with fastp
fastp \
  -i "${WORKDIR}/Female/SRR24576517_1.fastq" \
  -I "${WORKDIR}/Female/SRR24576517_2.fastq" \
  -o "${WORKDIR}/trimmed_reads/trimmed_SRR24576517_1.fastq" \
  -O "${WORKDIR}/trimmed_reads/trimmed_SRR24576517_2.fastq" \
  --html "${WORKDIR}/qc_trimmed/SRR24576517_fastp.html" \
  --json "${WORKDIR}/qc_trimmed/SRR24576517_fastp.json"

fastp \
  -i "${WORKDIR}/Male/SRR24576534_1.fastq" \
  -I "${WORKDIR}/Male/SRR24576534_2.fastq" \
  -o "${WORKDIR}/trimmed_reads/trimmed_SRR24576534_1.fastq" \
  -O "${WORKDIR}/trimmed_reads/trimmed_SRR24576534_2.fastq" \
  --html "${WORKDIR}/qc_trimmed/SRR24576534_fastp.html" \
  --json "${WORKDIR}/qc_trimmed/SRR24576534_fastp.json"

fastqc "${WORKDIR}/trimmed_reads/"*.fastq -o "${WORKDIR}/qc_trimmed"

# 5. Activate QIIME 2 environment (run interactively in your shell before qiime commands)
# conda activate qiime2-amplicon-2024.2

# Ensure manifest.tsv and metadata.tsv exist in ${WORKDIR} before importing:
# manifest.tsv columns (tab-separated): sampleid, forward-absolute-filepath, reverse-absolute-filepath
# metadata.tsv columns (tab-separated): sampleid, Condition

mkdir -p "${WORKDIR}/Demux_Dir" "${WORKDIR}/trimmed_demux_dir" "${WORKDIR}/Denoising_Dir" "${WORKDIR}/Taxonomy" "${WORKDIR}/Krona" "${WORKDIR}/Data_interpretation"

# 6. Import paired-end reads into QIIME 2
qiime tools import \
  --type 'SampleData[PairedEndSequencesWithQuality]' \
  --input-path "${WORKDIR}/manifest.tsv" \
  --output-path "${WORKDIR}/Demux_Dir/demux-paired-end.qza" \
  --input-format PairedEndFastqManifestPhred33V2

# 7. Primer trimming with cutadapt
qiime cutadapt trim-paired \
  --i-demultiplexed-sequences "${WORKDIR}/Demux_Dir/demux-paired-end.qza" \
  --p-front-f GTGCCAGCMGCCGCGGTAA \
  --p-front-r GGACTACHVGGGTWTCTAAT \
  --p-discard-untrimmed \
  --o-trimmed-sequences "${WORKDIR}/trimmed_demux_dir/trimmed_sequences.qza" \
  --verbose

qiime demux summarize \
  --i-data "${WORKDIR}/trimmed_demux_dir/trimmed_sequences.qza" \
  --o-visualization "${WORKDIR}/trimmed_demux_dir/trimmed_demux-paired-end.qzv"

# 8. Denoising with DADA2
qiime dada2 denoise-paired \
  --i-demultiplexed-seqs "${WORKDIR}/trimmed_demux_dir/trimmed_sequences.qza" \
  --p-trunc-len-f 200 \
  --p-trunc-len-r 170 \
  --p-n-threads 2 \
  --o-representative-sequences "${WORKDIR}/Denoising_Dir/rep-seqs-dada2.qza" \
  --o-table "${WORKDIR}/Denoising_Dir/table-dada2.qza" \
  --o-denoising-stats "${WORKDIR}/Denoising_Dir/stats-dada2.qza"

qiime feature-table summarize \
  --i-table "${WORKDIR}/Denoising_Dir/table-dada2.qza" \
  --o-visualization "${WORKDIR}/Denoising_Dir/table-dada2-summary.qzv"

qiime metadata tabulate \
  --m-input-file "${WORKDIR}/Denoising_Dir/stats-dada2.qza" \
  --o-visualization "${WORKDIR}/Denoising_Dir/stats-dada2.qzv"

# 9. Taxonomic classification & barplot (provide a compatible classifier .qza path)
# wget -O gg-classifier.qza "<URL_TO_COMPATIBLE_CLASSIFIER_QZA>"
qiime feature-classifier classify-sklearn \
  --i-classifier "${WORKDIR}/classifier.qza" \
  --i-reads "${WORKDIR}/Denoising_Dir/rep-seqs-dada2.qza" \
  --o-classification "${WORKDIR}/Taxonomy/taxonomy.qza"

qiime taxa barplot \
  --i-table "${WORKDIR}/Denoising_Dir/table-dada2.qza" \
  --i-taxonomy "${WORKDIR}/Taxonomy/taxonomy.qza" \
  --m-metadata-file "${WORKDIR}/metadata.tsv" \
  --o-visualization "${WORKDIR}/Taxonomy/taxa-bar-plots.qzv"

# 10. Optional Krona plot & exporting feature/taxonomy tables
# qiime krona collapse-and-plot \
#   --i-table "${WORKDIR}/Denoising_Dir/table-dada2.qza" \
#   --i-taxonomy "${WORKDIR}/Taxonomy/taxonomy.qza" \
#   --o-krona-plot "${WORKDIR}/Krona/krona_plot.qzv"

qiime tools export \
  --input-path "${WORKDIR}/Denoising_Dir/table-dada2.qza" \
  --output-path "${WORKDIR}/Data_interpretation/exported_otu_table"

biom convert \
  -i "${WORKDIR}/Data_interpretation/exported_otu_table/feature-table.biom" \
  --to-tsv \
  --header-key taxonomy \
  --output-fp "${WORKDIR}/Data_interpretation/final_otu_table.tsv"

qiime tools export \
  --input-path "${WORKDIR}/Taxonomy/taxonomy.qza" \
  --output-path "${WORKDIR}/Taxonomy/exported_taxonomy"