#!/usr/bin/env bash
#SBATCH --partition=spot-compute
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=20G

set -euo pipefail

usage() {
  cat >&2 <<'USAGE'
Usage:
  geomx_dcc_dge.sh CONFIG_FILE PROJECT_DIR PIPELINE_SCRIPT_DIR IMAGE_PATH R_LIBPATHS

Normally submitted by geomx_dcc_ppln.sh. The configuration file is sourced as
shell data and must define the variables required by geomx_dcc_dge.Rmd.
USAGE
}

if (( $# != 5 )); then usage; exit 64; fi

CONFIG_FULL_PATH=$1
PROJ_SCRIPT_DIR=$2
PPLN_SCRIPT_DIR=$3
IMAGE_PATH=$4
R_LIBPATHS=$5

for required_path in "$CONFIG_FULL_PATH" "$PROJ_SCRIPT_DIR" "$PPLN_SCRIPT_DIR" "$IMAGE_PATH" "$R_LIBPATHS"; do
  if [[ ! -e "$required_path" ]]; then
    printf 'Required path does not exist: %s\n' "$required_path" >&2
    exit 66
  fi
done

# shellcheck source=/dev/null
source "$CONFIG_FULL_PATH"

required_config_vars=(
  DCC_DIR PKC_FILE METADATA_DIR METADATA_SHEET METADATA_PROTOCOL_COLS
  METADATA_EXPDATA_COLS QC_MINSEGMENTREADS QC_PERCENTTRIMMED
  QC_PERCENTSTITCHED QC_PERCENTALIGNED QC_PERCENTSATURATION
  QC_MINNEGATIVECOUNT QC_MAXNTCCOUNT QC_MINNUCLEI QC_MINAREA QC_VARS
  QC_VARTHRESH QC_GENESPERSAMPLETHRESHGE QC_SAMPLESPERGENETHRESHGE
  VAR1 VAR2S RANDOM_VAR INDIV_ID_VAR SAMPLE_ID_VAR DO_ENRICHMENT MSIG_ORG
  MSIG_CATS_STR KEGG_ORG ORG_DB NCBI_KEY LFC_THRESH FDR_THRESH
  USER_GENE_LISTS_FILE OUT_DIR DE_ENGINE CONTRAST_TEXT HEATMAP_TOP_N
  VOLCANO_LABEL_TOP_N
)
missing_config_vars=()
for variable_name in "${required_config_vars[@]}"; do
  [[ -v "$variable_name" ]] || missing_config_vars+=("$variable_name")
done
if (( ${#missing_config_vars[@]} )); then
  printf 'Configuration is missing variables: %s\n' "${missing_config_vars[*]}" >&2
  exit 65
fi

case "$DE_ENGINE" in
  dream|mixedModelDE) ;;
  *) printf "DE_ENGINE must be 'dream' or 'mixedModelDE'; received %q.\n" "$DE_ENGINE" >&2; exit 65 ;;
esac

resolve_path() {
  local supplied=$1
  local allow_empty=${2:-false}
  if [[ -z "$supplied" ]]; then
    [[ "$allow_empty" == true ]] && { printf ''; return 0; }
    return 1
  fi
  supplied=${supplied/#\~/$HOME}
  if [[ "$supplied" = /* ]]; then printf '%s' "$supplied"; else printf '%s/%s' "$PROJ_SCRIPT_DIR" "$supplied"; fi
}

DCC_FULL_PATH=$(resolve_path "$DCC_DIR")
PKC_FULL_PATH=$(resolve_path "$PKC_FILE")
META_FULL_PATH=$(resolve_path "$METADATA_DIR")
GOIS_FULL_PATH=$(resolve_path "$USER_GENE_LISTS_FILE" true)
OUT_FULL_PATH=$(resolve_path "$OUT_DIR")

[[ -d "$DCC_FULL_PATH" ]] || { printf 'DCC directory not found: %s\n' "$DCC_FULL_PATH" >&2; exit 66; }
[[ -f "$PKC_FULL_PATH" ]] || { printf 'PKC file not found: %s\n' "$PKC_FULL_PATH" >&2; exit 66; }
[[ -d "$META_FULL_PATH" ]] || { printf 'Metadata directory not found: %s\n' "$META_FULL_PATH" >&2; exit 66; }
[[ -z "$GOIS_FULL_PATH" || -f "$GOIS_FULL_PATH" ]] || { printf 'User gene-list file not found: %s\n' "$GOIS_FULL_PATH" >&2; exit 66; }

mkdir -p -- "$OUT_FULL_PATH" "${OUT_FULL_PATH}/site_libs"
OUT_FULL_PATH=$(realpath "$OUT_FULL_PATH")
RMD_FILE="${PPLN_SCRIPT_DIR}/geomx_dcc_dge.Rmd"
[[ -f "$RMD_FILE" ]] || { printf 'Main R Markdown document not found: %s\n' "$RMD_FILE" >&2; exit 66; }

THREADS=${SLURM_CPUS_PER_TASK:-1}
[[ "$THREADS" =~ ^[1-9][0-9]*$ ]] || THREADS=1
export OMP_NUM_THREADS=$THREADS OPENBLAS_NUM_THREADS=$THREADS MKL_NUM_THREADS=$THREADS VECLIB_MAXIMUM_THREADS=$THREADS NUMEXPR_NUM_THREADS=$THREADS

gecos=$(getent passwd "$(whoami)" | cut -d : -f 5 || true)
if [[ -n "$gecos" ]]; then
  IFS=', ' read -r account_name surname given_name _ <<< "$gecos"
  if [[ -n "${given_name:-}" && -n "${surname:-}" && -n "${account_name:-}" ]]; then
    PROJ_AUTHOR_TXT="${given_name} ${surname} (${account_name}@abdn.ac.uk)"
  else
    PROJ_AUTHOR_TXT=$gecos
  fi
else
  PROJ_AUTHOR_TXT=${USER:-Unknown user}
fi

printf 'Host: %s\nConfig: %s\nDCC directory: %s\nPKC file: %s\nMetadata directory: %s\nOutput directory: %s\nDE engine: %s\nThreads: %s\n' \
  "$(hostname)" "$CONFIG_FULL_PATH" "$DCC_FULL_PATH" "$PKC_FULL_PATH" "$META_FULL_PATH" "$OUT_FULL_PATH" "$DE_ENGINE" "$THREADS"

module load singularity/4.1.0
cleanup() { module unload singularity/4.1.0 >/dev/null 2>&1 || true; }
trap cleanup EXIT
if command -v singularity >/dev/null 2>&1; then CONTAINER_RUNTIME=singularity
elif command -v apptainer >/dev/null 2>&1; then CONTAINER_RUNTIME=apptainer
else printf 'Neither singularity nor apptainer is available after loading singularity/4.1.0.\n' >&2; exit 69
fi

"$CONTAINER_RUNTIME" exec \
  --bind "${HOME}:${HOME}:rw" \
  --bind /run:/run \
  --bind /uoa/scratch:/uoa/scratch:rw \
  --bind /tmp:/tmp:rw \
  --bind "${PROJ_SCRIPT_DIR}:${PROJ_SCRIPT_DIR}:rw" \
  --pwd "$PROJ_SCRIPT_DIR" \
  --home "$HOME" \
  "$IMAGE_PATH" \
  Rscript --vanilla - \
    "$PROJ_AUTHOR_TXT" "$PPLN_SCRIPT_DIR" "$PROJ_SCRIPT_DIR" "$DCC_FULL_PATH" \
    "$PKC_FULL_PATH" "$META_FULL_PATH" "$METADATA_SHEET" "$METADATA_PROTOCOL_COLS" \
    "$METADATA_EXPDATA_COLS" "$QC_MINSEGMENTREADS" "$QC_PERCENTTRIMMED" \
    "$QC_PERCENTSTITCHED" "$QC_PERCENTALIGNED" "$QC_PERCENTSATURATION" \
    "$QC_MINNEGATIVECOUNT" "$QC_MAXNTCCOUNT" "$QC_MINNUCLEI" "$QC_MINAREA" \
    "$QC_VARS" "$QC_VARTHRESH" "$QC_GENESPERSAMPLETHRESHGE" \
    "$QC_SAMPLESPERGENETHRESHGE" "$VAR1" "$VAR2S" "$RANDOM_VAR" \
    "$INDIV_ID_VAR" "$SAMPLE_ID_VAR" "$DO_ENRICHMENT" "$MSIG_ORG" \
    "$MSIG_CATS_STR" "$KEGG_ORG" "$ORG_DB" "$NCBI_KEY" "$LFC_THRESH" \
    "$FDR_THRESH" "$GOIS_FULL_PATH" "$THREADS" "$OUT_FULL_PATH" "$DE_ENGINE" \
    "$CONTRAST_TEXT" "$HEATMAP_TOP_N" "$VOLCANO_LABEL_TOP_N" "$R_LIBPATHS" <<'RSCRIPT'
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 43L) stop("Internal error: expected 43 arguments, received ", length(args), call. = FALSE)

parse_number <- function(value, name) {
  result <- suppressWarnings(as.numeric(value))
  if (length(result) != 1L || !is.finite(result)) stop(name, " must be finite numeric; received '", value, "'.", call. = FALSE)
  result
}
parse_integer <- function(value, name) {
  result <- suppressWarnings(as.integer(value))
  if (length(result) != 1L || is.na(result) || result < 1L) stop(name, " must be a positive integer; received '", value, "'.", call. = FALSE)
  result
}
split_csv <- function(value) {
  if (!nzchar(value)) character() else trimws(strsplit(value, ",", fixed = TRUE)[[1]])
}

library_path <- args[[43]]
if (nzchar(library_path)) {
  supplied <- strsplit(library_path, .Platform$path.sep, fixed = TRUE)[[1]]
  supplied <- supplied[nzchar(supplied)]
  if (length(supplied)) .libPaths(c(supplied, .libPaths()))
}

rmd_dir <- args[[2]]
out_dir <- args[[38]]
render_params <- list(
  proj_author = args[[1]], rmd_dir = rmd_dir, proj_script_dir = args[[3]],
  dcc_dir = args[[4]], pkc_file = args[[5]], metadata_dir = args[[6]],
  metadata_sheet = args[[7]], metadata_protocol_cols = split_csv(args[[8]]),
  metadata_expdata_cols = split_csv(args[[9]]),
  qc_minSegmentReads = parse_number(args[[10]], "qc_minSegmentReads"),
  qc_percentTrimmed = parse_number(args[[11]], "qc_percentTrimmed"),
  qc_percentStitched = parse_number(args[[12]], "qc_percentStitched"),
  qc_percentAligned = parse_number(args[[13]], "qc_percentAligned"),
  qc_percentSaturation = parse_number(args[[14]], "qc_percentSaturation"),
  qc_minNegativeCount = parse_number(args[[15]], "qc_minNegativeCount"),
  qc_maxNTCCount = parse_number(args[[16]], "qc_maxNTCCount"),
  qc_minNuclei = parse_number(args[[17]], "qc_minNuclei"),
  qc_minArea = parse_number(args[[18]], "qc_minArea"), qc_vars = args[[19]],
  qc_varThresh = args[[20]],
  qc_genesPerSampleThreshGe = parse_number(args[[21]], "qc_genesPerSampleThreshGe"),
  qc_samplesPerGeneThreshGe = parse_number(args[[22]], "qc_samplesPerGeneThreshGe"),
  var1 = args[[23]], var2s = args[[24]], random_var = args[[25]],
  indiv_id_var = args[[26]], sample_id_var = args[[27]], do_enrichment = args[[28]],
  msig_org = args[[29]], msig_cats = args[[30]], kegg_org = args[[31]],
  org_db = args[[32]], ncbi_key = args[[33]],
  lfc_thresh = parse_number(args[[34]], "lfc_thresh"),
  fdr_thresh = parse_number(args[[35]], "fdr_thresh"),
  user_gene_lists_file = args[[36]], threads = parse_integer(args[[37]], "threads"),
  out_dir = out_dir, de_engine = args[[39]], contrast_text = args[[40]],
  heatmap_top_n = parse_integer(args[[41]], "heatmap_top_n"),
  volcano_label_top_n = parse_integer(args[[42]], "volcano_label_top_n")
)
cat("R library paths:\n"); print(.libPaths())
cat("GeoMx render parameters:\n"); print(render_params)

rmarkdown::render(
  input = file.path(rmd_dir, "geomx_dcc_dge.Rmd"),
  run_pandoc = TRUE,
  clean = TRUE,
  output_file = file.path(out_dir, "geomx_dcc_dge.html"),
  output_options = list(lib_dir = file.path(out_dir, "site_libs")),
  intermediates_dir = tempdir(),
  params = render_params,
  envir = new.env(parent = globalenv())
)
print(sessionInfo())
RSCRIPT

printf 'GeoMx DCC report completed successfully: %s\n' "${OUT_FULL_PATH}/geomx_dcc_dge.html"
