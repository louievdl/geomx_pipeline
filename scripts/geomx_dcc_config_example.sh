# GeoMx DSP DCC pipeline example configuration
#
# Paths are resolved relative to the directory from which the pipeline is run,
# unless a comment below says otherwise. Values have intentionally been left
# unchanged from the supplied example.

# -----------------------------------------------------------------------------
# Input files and metadata
# -----------------------------------------------------------------------------
DCC_DIR="data/" # Directory containing the GeoMx .dcc files.
PKC_FILE="pkc/GeoMx_Hs_CTA_v1.0.pkc" # GeoMx probe-configuration (.pkc) file.
METADATA_DIR="metadata" # Directory expected to contain exactly one XLSX metadata workbook.
METADATA_SHEET="metadata" # Worksheet containing segment metadata; quote names containing spaces.
METADATA_PROTOCOL_COLS="Aoi,Roi" # Comma-separated protocol columns identifying AOIs and ROIs.
METADATA_EXPDATA_COLS="Panel" # Comma-separated experiment-data columns to import from metadata.

# -----------------------------------------------------------------------------
# Segment-level quality-control thresholds
# -----------------------------------------------------------------------------
# These values are the minimum acceptable metrics unless the variable name says
# MAX. Percentages are expressed on the 0-100 scale.
QC_MINSEGMENTREADS=1000 # Minimum sequencing reads assigned to a segment.
QC_PERCENTTRIMMED=80 # Minimum percentage of reads successfully trimmed to barcode sequence.
QC_PERCENTSTITCHED=80 # Minimum percentage of paired-end reads successfully merged.
QC_PERCENTALIGNED=75 # Minimum percentage of stitched reads aligned to reference barcodes.
QC_PERCENTSATURATION=30 # Minimum estimated barcode saturation; higher values indicate greater library complexity sampling.
QC_MINNEGATIVECOUNT=1 # Minimum count observed among negative-control probes used for LOQ estimation.
QC_MAXNTCCOUNT=9000 # Maximum count from non-targeting controls.
QC_MINNUCLEI=20 # Minimum nuclei per segment, where nuclei counts are relevant.
QC_MINAREA=1000 # Minimum segment area in square micrometres.

# Variables and reference thresholds used for QC histograms. Keep the two lists
# in the same order and with the same number of entries.
QC_VARS="Trimmed (%),Stitched (%),Aligned (%),Saturated (%),Area,Nuclei"
QC_VARTHRESH="80,80,75,50,1000,20"

# Detection-based filtering after segment QC.
QC_GENESPERSAMPLETHRESHGE=0.01 # Exclude segments if no more than this fraction of genes exceeds LOQ.
QC_SAMPLESPERGENETHRESHGE=0.05 # Retain genes detected above LOQ in more than this fraction of retained segments.

# -----------------------------------------------------------------------------
# Experimental design and identifiers
# -----------------------------------------------------------------------------
# Level order is significant. For VAR1 and VAR2S, list the reference/control
# level first, followed by the remaining levels.
VAR1="Disease:Con,Dis1,Dis2" # Main variable: column name, colon, then ordered levels.
VAR2S="Segment:StainNeg,StainPos1,StainPos2" # Second variable tested with VAR1, using the same syntax.
RANDOM_VAR="Patient / Roi" # Random-effects term; slash notation represents nested effects.
INDIV_ID_VAR="Patient" # Individual identifier used where several segments come from one person or specimen.
SAMPLE_ID_VAR="Sample_ID" # Column containing the unique sample or segment identifier.

# -----------------------------------------------------------------------------
# Enrichment settings
# -----------------------------------------------------------------------------
DO_ENRICHMENT="false" # Set to "true" to run enrichment analysis, otherwise "false".
MSIG_ORG="human" # msigdbr organism string; use "x" to skip MSigDB analysis.
# Alternative MSigDB collection examples:
# MSIG_CATS_STR="C8,H"
# MSIG_CATS_STR="C2,C3,C4,C5,C6,C7,C8,H"
# MSIG_CATS_STR="C2,C3,C5,H"
MSIG_CATS_STR="C2,C5,H" # Comma-separated MSigDB collection identifiers.
KEGG_ORG="hsa" # KEGG organism code; use "x" to skip KEGG analysis.
ORG_DB="org.Hs.eg.db" # Bioconductor annotation package for GO associations and identifier conversion; use "x" to disable.
NCBI_KEY="ENTREZID" # Annotation-database key containing NCBI Gene identifiers.
LFC_THRESH=0.5 # Absolute log2 fold-change threshold used for gene-list enrichment.
FDR_THRESH=0.25 # Adjusted-p-value threshold for genes and enriched categories.
USER_GENE_LISTS_FILE="" # Optional tab-delimited gene-list file: one list per column, no spaces in column names, empty cells ignored.

# -----------------------------------------------------------------------------
# Output location
# -----------------------------------------------------------------------------
OUT_DIR="results" # Results directory, created if absent.

# -----------------------------------------------------------------------------
# Differential-expression model
# -----------------------------------------------------------------------------
# dream uses variancePartition and fits random effects across the full dataset.
# mixedModelDE uses the GeoMxTools implementation and fits the analysed subset.
DE_ENGINE="dream" # Allowed values: "dream" or "mixedModelDE".

# The pipeline combines VAR1 and VAR2S levels into one COMBI factor. Leave this
# empty to generate the standard pairwise contrasts automatically. Otherwise,
# separate named contrast definitions with |.
CONTRAST_TEXT=""  # Blank => auto-generate pairwise contrasts as before; otherwise specify as "????????????????????????????"

# Contrast terms use combined labels of the form Var1Level_Var2Level.
# A simple comparison has two terms, for example:
#   Dis1_StainNeg-Con_StainNeg
# A named interaction compares two differences, for example:
#   IntDisease1Stain1=(Dis1_StainPos1-Dis1_StainNeg)-(Con_StainPos1-Con_StainNeg)
CONTRAST_TEXT="Disease1_StainNeg=Dis1_StainNeg-Con_StainNeg|IntDisease1Stain1=(Dis1_StainPos1-Dis1_StainNeg)-(Con_StainPos1-Con_StainNeg)"

# -----------------------------------------------------------------------------
# Differential-expression visualisation
# -----------------------------------------------------------------------------
HEATMAP_TOP_N=50 # Number of leading genes displayed in each heatmap.
VOLCANO_LABEL_TOP_N=30 # Number of leading genes eligible for labels on each volcano plot.
