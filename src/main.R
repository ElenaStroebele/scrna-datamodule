# Main functions for the OmniBenchmark module

#' Process data using parsed command-line arguments
#'
#' @param args Parsed arguments containing:
#'   - output_dir: Output directory path
#'   - name: Module name
suppressPackageStartupMessages({
  library(SingleCellExperiment)
  library(jsonlite)
})

# Called by run.R
process_data <- function(args) {
  dir.create(args$output_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- function(suffix) file.path(args$output_dir, paste0(args$name, suffix))
  
  # 1. Load 
  in_path <- file.path(args$data_dir, args$variant, paste0("id_", args$sim_id, ".Rds"))
  if (!file.exists(in_path)) stop("Input file not found: ", in_path)
  sim <- readRDS(in_path)
  
  # 2. Convert to the standard format 
  sce <- SingleCellExperiment(
    assays = list(counts = counts(sim)),
    colData = DataFrame(
      sample = as.character(sim$Batch),
      condition = factor(sim$type, levels = c("reference", "query")),
      row.names = colnames(sim)
    ),
    reducedDims = list(embedding = reducedDim(sim, "pca.corrected"))
  )
  rownames(sce) <- rownames(sim)
  
  # 3. Ground truth: perturbed genes; the control variant has no DE 
  is_de <- if (args$variant == "perturbed") {
    as.logical(rowData(sim)$gene_perturbed)
  } else {
    rep(FALSE, nrow(sim))
  }
  
  # 4. Dataset info
  info <- list(
    dataset_type = "simulated",
    variant = args$variant,
    sim_id = args$sim_id,
    group_prob = unique(sim$group_prob)[1],
    de_prob = unique(sim$de_prob)[1],
    de_fac = unique(sim$de_fac)[1],
    embedding = "pca.corrected",
    n_cells = ncol(sce),
    n_genes = nrow(sce),
    n_samples_reference = length(unique(sce$sample[sce$condition == "reference"])),
    n_samples_query = length(unique(sce$sample[sce$condition == "query"]))
  )
  
  # 5. Write the three outputs 
  saveRDS(sce, out_file(".sce.rds"))
  
  write.table(data.frame(gene = rownames(sce), is_de = is_de),
              out_file(".truth.tsv"),
              sep = "\t", quote = FALSE, row.names = FALSE)
  
  write_json(info, out_file(".info.json"), auto_unbox = TRUE, pretty = TRUE, na = "null")
}
