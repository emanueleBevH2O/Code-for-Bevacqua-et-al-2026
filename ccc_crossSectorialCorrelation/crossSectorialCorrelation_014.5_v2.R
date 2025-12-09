#!/usr/bin/env Rscript

# This script produces Extended Data Table 1 and 2, as well as ExtendedDataFigure9 and ExtendedDataFigure10


# This script is run by start file in bbb folder. Alternatively it can be run via:
# Rscript --vanilla /home/bevacqua/globalStorylines/ccc_crossSectorialCorrelation/crossSectorialCorrelation_014.5_v2.R


# Libraries
library(ncdf4)
library(ncdf4.helpers)
library(maps)
library(fields)
library(RColorBrewer)
library(zoo)
library(session)

DeltaTwarming=2
preindustrialPeriod=c(1851,1900)
ssp="ssp585"




# Fuction for making colors transparent
t_col <- function(color, percent = 50, name = NULL) {
  
  ## Get RGB values for named color
  rgb.val <- col2rgb(color)
  
  ## Make new color using input color as base and alpha set by transparency
  t.col <- rgb(rgb.val[1], rgb.val[2], rgb.val[3],
                max = 255,
                alpha = (100 - percent) * 255 / 100,
                names = name)
  
  ## Save the color
  invisible(t.col)
}





ListModels=list()
ListModels_rip=list()
ListSMILE_rip=list()
SMILElist=list()
value=list()
labelsSectors=list()
labelsSectors_shortTable=list()

YLABisimip=list()



# Thresholds used to derive extreme storylines based on impact functions in other routine
thValLow=list()
thValHigh=list()






ListSectors=c("pr_PopulatedArea","mrso_CropRegions","fwi_Forests","tasmax_LowIncomeCountries","tos_Fisheries")
Nsectors=length(ListSectors)
iSector=0
for(nameExperiment in ListSectors)
{
  iSector=iSector+1

  nameVariable <- sub("_.*", "", nameExperiment)

  if(nameVariable=="fwi")
  {
    #mask="Forests"
    #nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    day_Amon_Lmon="day"
    subsetFileName="_annualMaxima"
  }
  if(nameVariable=="pr")
  {
    #mask="PopulatedArea"
    #nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    fractionPopThreshold=0.90 # Consider change in the extremes averaged (spatially weighted by area grid point) over the smallest area where 100*fractionPopThreshold % of total population live
    day_Amon_Lmon="day"
    subsetFileName=paste("_annualMaxima","_methodPopulationFraction",fractionPopThreshold,sep="")
  }
  if(nameVariable=="mrso")
  {
    #mask="CropRegions"
    #nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    TextremeMarginal=5 #years
    day_Amon_Lmon="Lmon"
    subsetFileName=paste("_TextMarg",TextremeMarginal,"yrs",sep="")
  }
  if(nameVariable=="tasmax")
  {
    #mask="LowIncomeCountries"
    #nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    day_Amon_Lmon="day"
    subsetFileName="_annualMaxima"
  }
  if(nameVariable=="tos")
  {
    #mask="Fisheries"
    #nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    TextremeMarginal=10 #years
    day_Amon_Lmon="Omon"
    subsetFileName=paste("_TextMarg",TextremeMarginal,"yrs",sep="")
  }
  directorySaveOut=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/savedOutputR_",nameExperiment,sep="")
  





  if(nameExperiment=="pr_PopulatedArea")
  {
    labelsSectors[[iSector]]="ΔRx5day over\nhighly populated\nareas (%)" 
    labelsSectors_shortTable[[iSector]]="Precipitation extremes in populated areas"
    YLABisimip[[iSector]]=expression(paste(Delta,"Rx5day over highly populated areas (%)"))
    #
    # Thresholds used to define extreme climate outcomes (manually set as in the other file in folder bbb)
    thValLow[[iSector]]=0.08
    thValHigh[[iSector]]=0.92
  }
  if(nameExperiment=="mrso_CropRegions")
  {
    labelsSectors[[iSector]]="Δ Drought frequency\nover\nbreadbaskets (%)" 
    labelsSectors_shortTable[[iSector]]="Droughts over breadbaskets"
    YLABisimip[[iSector]]=expression(paste(Delta," Drought frequency over breadbaskets (%)"))
    #
    # Thresholds used to define extreme climate outcomes (manually set as in the other file in folder bbb)
    thValLow[[iSector]]=0.08
    thValHigh[[iSector]]=0.92
  }
  if(nameExperiment=="fwi_Forests")
  {
    labelsSectors[[iSector]]="ΔFWIx over\nforests" 
    labelsSectors_shortTable[[iSector]]="Fire weather in forests"
    YLABisimip[[iSector]]=expression(paste(Delta,"FWIx over forests"))
    #
    # Thresholds used to define extreme climate outcomes (manually set as in the other file in folder bbb)
    thValLow[[iSector]]=0.12
    thValHigh[[iSector]]=0.88
  }
  if(nameExperiment=="tasmax_LowIncomeCountries")
  {
    labelsSectors[[iSector]]="ΔTXx over\nlow-income\ncountries (°C)" 
    labelsSectors_shortTable[[iSector]]="Heat in low-income countries"
    YLABisimip[[iSector]]=expression(paste(Delta,"TXx over low-income countries"," (°C"^"",")"))
    #
    # Thresholds used to define extreme climate outcomes (manually set as in the other file in folder bbb)
    thValLow[[iSector]]=0.08
    thValHigh[[iSector]]=0.92
  }
  if(nameExperiment=="tos_Fisheries")
  {
    labelsSectors[[iSector]]="ΔSSText over\nfisheries (°C)" 
    labelsSectors_shortTable[[iSector]]="High oceanic temperature over Fisheries"
    YLABisimip[[iSector]]=expression(paste(Delta,"SSText over fisheries"," (°C"^"",")"))
    #
    # Thresholds used to define extreme climate outcomes (manually set as in the other file in folder bbb)
    thValLow[[iSector]]=0.08
    thValHigh[[iSector]]=0.92
  }

  
  # Restoring files from previous runs of individual sectors.  
  MEANdelta_2K=NA
  ListModels_2K=NA
  ListModels_rip_2K=NA 
  tryCatch({
  restore.session(file = paste(directorySaveOut,
                        "/001_output_", DeltaTwarming, "K_info",
                        "_preindustrialPeriod", preindustrialPeriod[1], "-", preindustrialPeriod[2],
                        "_PlusXdegExp", DeltaTwarming,
                        subsetFileName,
                        "_ssp", ssp,
                        "_v2.Rdata", sep = ""))
  }, error=function(e){})


  value[[iSector]]=unlist(MEANdelta_2K$MetricStorylines)[iSingleEnsembleMember_2K]
  ListModels[[iSector]]=unlist(ListModels_2K)[iSingleEnsembleMember_2K]
  ListModels_rip[[iSector]]=unlist(ListModels_rip_2K)[iSingleEnsembleMember_2K]
  #
  # This is to pick also the same rip (I mean ripf) when making the scatterplot
  # cbind(ListModels[[iSector]],ListModels_rip[[iSector]])
  ListModels[[iSector]]=paste(ListModels[[iSector]]," (",ListModels_rip[[iSector]],")",sep="")
  #
  #
  #
  # Identify rips of used SMILEs
  #
  # Identify SMILEs (models that appear more than once)
  SMILElist[[ListSectors[iSector]]]=unique(unlist(ListModels_2K[duplicated(ListModels_2K)]))
  #
  # Find indices of all occurrences of SMILE models 
  i <- which(unlist(ListModels_2K) %in% SMILElist[[ListSectors[iSector]]])
  #
  ListSMILE_rip[[ListSectors[iSector]]]=cbind(unlist(ListModels_2K)[i],unlist(ListModels_rip_2K)[i],unlist(MEANdelta_2K$MetricStorylines)[i])
}












# Combine fdata from all sectors
{
  # Combine all the models into a single vector
  all_models <- unique(unlist(ListModels))
  
  # Create an empty dataframe with dynamic column names
  df <- data.frame(models = character(), stringsAsFactors = FALSE)
  
  for (i in 1:Nsectors) {
    df[[ListSectors[i]]] <- numeric()  # Dynamically create value columns
  }
  
  # Iterate over each model
  for (model in all_models) {
    # Initialize a row with the model name
    row <- data.frame(models = model, stringsAsFactors = FALSE)
    
    # Dynamically assign values from each sector
    for (i in 1:Nsectors) {
      index <- match(model, ListModels[[i]])
      row[[ListSectors[i]]] <- ifelse(is.na(index), NA, value[[i]][index])
    }
    
    # Append the row to the dataframe
    df <- rbind(df, row)
  }
}











formatImage="png"
RESpng=600

widthPerPanel=2102.1
heightPerPanel=1624.35
fractionPalette=0.2

cex.main=1.3
mainTitle.line=-0.8

cex.axis=1.2
cex.legendPalette=1.0
lengthTCKlegend=-0.15
legend.lineDrawPalette=2.0



directoryIMG=paste("/home/bevacqua/globalStorylines/ccc_crossSectorialCorrelation/IMG",
                  "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                    "_PlusXdegExp",DeltaTwarming,
                     "_v2",sep="")
# If the directory already exists, it will not do anything (so nothing will be deleted) and just send a wamring! ;)
dir.create(file.path(directoryIMG), showWarnings = TRUE)  





################################################################################
########## START: PRINT TABLES for Supplmentary information ####################
print(df)

# Version 3 [Extended Data Table 1, single ensemble member], Table with colored cells for all models (based on decile groups) and underlining&bold the top and bottom models used for storylines
{
  library(dplyr)           # data handling (sorting, etc.)
  library(RColorBrewer)    # Brewer palettes (RdYlBu)

  # =========================
  # Color palette & deciles
  # =========================
  # 10-color diverging palette (RdYlBu) reversed to run blue -> red.
  # RdYlBu has bright yellows in the center (no white); reversal yields deep blue to deep red.
  hex_pal <- rev(brewer.pal(10, "RdYlBu"))

  # Define LaTeX named colors decile01..decile10 once (printed before the table).
  # Requires: \usepackage[table]{xcolor}
  for (k in seq_along(hex_pal)) {
    cat(sprintf("\\definecolor{decile%02d}{HTML}{%s}\n",
                k, gsub("#","", toupper(hex_pal[k]))))
  }

  # Sector-wise decile breaks (0%, 10%, ..., 100%) using non-NA values in each sector column.
  # decile_breaks[[j-1]] corresponds to column j in df (j >= 2).
  decile_breaks <- lapply(2:ncol(df), function(j) {
    quantile(df[[j]], probs = seq(0, 1, by = 0.1), na.rm = TRUE, type = 8)
  })

  # =========================
  # Custom high/low thresholds used for identifying the storylines
  # =========================
  thValHigh_quantiles <- sapply(2:ncol(df), function(j)
    quantile(df[[j]], probs = thValHigh[[j-1]], na.rm = TRUE, type = 8)
  )
  thValLow_quantiles <- sapply(2:ncol(df), function(j)
    quantile(df[[j]], probs = thValLow[[j-1]], na.rm = TRUE, type = 8)
  )


  # =========================
  # Helper: cell background by decile; text normal;
  #         bold only if beyond custom thresholds (storyline emphasis)
  # =========================
  # - Every numeric value gets a background color via \cellcolor{decileXX}.
  # - Text is plain (non-bold) by default for readability.
  # - Values above thValHigh or below thValLow are printed bold and underlined.
  cell_by_decile_threshold_boldextremes <- function(val, j_idx) {
    if (is.na(val)) return("--")

    # Determine decile index d in 1..10 for column j_idx
    brks <- decile_breaks[[j_idx - 1]]
    d <- findInterval(val, brks, rightmost.closed = TRUE)
    d <- max(1, min(10, d))
    colname <- sprintf("decile%02d", d)

    # Base content (rounded number)
    val_str <- as.character(round(val, 2))

    # Thresholds for this sector
    hi <- thValHigh_quantiles[j_idx - 1]
    lo <- thValLow_quantiles[j_idx - 1]

    if (!is.na(hi) && val > hi) {
      # TOP extreme: background + bold + underline
      sprintf("\\cellcolor{%s}\\underline{\\textbf{%s}}", colname, val_str)
    } else if (!is.na(lo) && val < lo) {
      # BOTTOM extreme: background + bold (no underline)
      sprintf("\\cellcolor{%s}\\underline{\\textbf{%s}}", colname, val_str)
    } else {
      # Normal: background + normal text
      sprintf("\\cellcolor{%s}%s", colname, val_str)
    }
  }


  # =========================
  # CONSISTENT ORDER + NUMERIC IDS (used by both table and plot)
  # =========================
  o <- order(tolower(trimws(as.character(df[[1]]))), na.last = TRUE, method = "radix")   # <<< ADDED
  df_sorted_alphabetically <- df[o, , drop = FALSE]                                      # <<< ADDED
  rownames(df_sorted_alphabetically) <- NULL                                             # <<< ADDED
  model_ids <- seq_len(nrow(df_sorted_alphabetically))                                   # <<< ADDED





  # =========================
  # Begin LaTeX table
  # =========================
  cat("\\begin{table}\n")
  cat("\\renewcommand\\tablename{Extended Data Table}\n")
  cat("\\begin{center}\n")
  cat("\\vspace{-1.22cm}\n")
  cat("\\scriptsize\n")

  # Column format: one left-justified model column + (ncol(df)-1) centered sector columns
  col_format <- paste("l", paste(rep("c", ncol(df) - 1), collapse = " "), sep = " ")
  cat(paste0("\\begin{tabular}{", col_format, "}\n"))
  cat("\\hline\n")

  # Column headers (duplicated lines)
  sector_labels <- if (exists("labelsSectors_shortTable")) {
    labelsSectors_shortTable[1:(ncol(df) - 1)]
  } else {
    rep("TEXT", ncol(df) - 1)
  }
  cat("                        & ", paste(sector_labels, collapse = " & "), " \\\\\n")
  cat("                      & ", paste(sector_labels, collapse = " & "), " \\\\\n")
  cat("Model (ensemble member) & ", paste(sector_labels, collapse = " & "), " \\\\\n")
  cat("\\hline\n")

  
  # =========================
  # Table body (per-model rows)
  # =========================
  for (i in 1:nrow(df_sorted_alphabetically)) {
    model_name <- df_sorted_alphabetically[i, 1]
    # Map each sector value to a LaTeX-formatted string via color_by_decile_thresholdbold()
    values <- sapply(2:ncol(df_sorted_alphabetically), function(j) {
      val <- df_sorted_alphabetically[i, j]
      if (!is.na(val)) cell_by_decile_threshold_boldextremes(val, j) else "--"
    })
    # Print row
    #
    # Prefix the first column with the numeric ID so it matches the plot:
    cat(paste0(model_ids[i], ". ", model_name), " & ",                                 # <<< CHANGED
        paste(values, collapse = " & "), " \\\\\n", sep = "")

  }

  # =========================
  # Totals line (count of non-NA models per sector)
  # =========================
  n_models <- sapply(2:ncol(df), function(j) sum(!is.na(df[[j]])))
  cat("\\hline\n")
  cat("Total number of employed models & ", paste(n_models, collapse = " & "), " \\\\\n")




  # =========================
  # End LaTeX table
  # =========================
  cat("\\\\\n")
  cat("\\end{tabular}\n")
  #
  #HERE LEGEND
  # ---- Decile legend (place after your table) ----
  # Requires: \usepackage{xcolor} and \usepackage{colortbl} in LaTeX preamble
  cat("\\vspace{0.7cm}\n")
  cat("\\newlength{\\swatchw}\\setlength{\\swatchw}{0.5cm}\n")
  cat("\\newlength{\\swatchh}\\setlength{\\swatchh}{0.06cm}\n")
  cat("\\newcommand{\\swatch}[1]{\\colorbox{#1}{\\rule{0pt}{\\swatchh}\\hspace{\\swatchw}}}\n")
  cat("\\begin{tabular}{@{}*{10}{c}@{}}\n")
  cat("\\swatch{decile01}&\\swatch{decile02}&\\swatch{decile03}&\\swatch{decile04}&\\swatch{decile05}&\n")
  cat("\\swatch{decile06}&\\swatch{decile07}&\\swatch{decile08}&\\swatch{decile09}&\\swatch{decile10}\\\\\n")
  cat("\\footnotesize 0--10\\% & 10--20\\% & 20--30\\% & 30--40\\% & 40--50\\% &\n")
  cat("\\footnotesize 50--60\\% & 60--70\\% & 70--80\\% & 80--90\\% & 90--100\\% \\\\\n")
  cat("\\end{tabular}\n")
  cat("\\vspace{-1.3cm}\n")
  #
  cat("\\end{center}\n")
  cat("\\caption{XXXXXXXXXX}\n")
  cat("\\label{table_models}\n")
  cat("\\end{table}\n")
}



# Version 3 [Extended Data Table 2, SMILEs]
{
  # ---- Libraries ----
  library(dplyr)           # data handling (sorting, etc.)
  library(RColorBrewer)    # Brewer palettes (RdYlBu)

  


  # =========================
  # Begin LaTeX table
  # =========================
  cat("\\begin{table}\n")
  cat("\\renewcommand\\tablename{Extended Data Table}\n")
  cat("\\begin{center}\n")
  cat("\\vspace{-0.65cm}\n")
  cat("\\footnotesize\n")

  # Column format: one left-justified model column + (ncol(df)-1) centered sector columns
  col_format <- paste("l", paste(rep("c", ncol(df) - 1), collapse = " "), sep = " ")
  cat(paste0("\\begin{tabular}{", col_format, "}\n"))
  cat("\\hline\n")

  # Column headers (duplicated lines)
  sector_labels <- if (exists("labelsSectors_shortTable")) {
    labelsSectors_shortTable[1:(ncol(df) - 1)]
  } else {
    rep("TEXT", ncol(df) - 1)
  }
  cat("                        & ", paste(sector_labels, collapse = " & "), " \\\\\n")
  cat("                      & ", paste(sector_labels, collapse = " & "), " \\\\\n")
  cat("Model (ensemble member) & ", paste(sector_labels, collapse = " & "), " \\\\\n")
  cat("\\hline\n")


  


  # Advanced, it prints multiple lines for models that have different ensemble members across different sectors, and prints also the name of the members authomatically. 
  {
    # Turn a sorted integer vector like c(1,2,3,7,8) into "r1–3,r7–8"
    format_r_runs <- function(r_vals) {
      if (!length(r_vals)) return("")
      r_vals <- sort(unique(as.integer(r_vals)))
      out <- c()
      start <- r_vals[1]; prev <- r_vals[1]
      for (i in 2:length(r_vals)) {
        if (r_vals[i] == prev + 1) {
          prev <- r_vals[i]
        } else {
          out <- c(out, if (start == prev) sprintf("r%d", start) else sprintf("r%d–%d", start, prev))
          start <- r_vals[i]; prev <- r_vals[i]
        }
      }
      out <- c(out, if (start == prev) sprintf("r%d", start) else sprintf("r%d–%d", start, prev))
      paste(out, collapse = ",")
    }

    # Compact member IDs like r1i1p1f1, r2i1p1f1, r3i1p2f1 -> "r1–2(i1p1f1), r3(i1p2f1)"
    compact_members <- function(members) {
      members <- sort(unique(members))
      # Try to parse "r<number>i<number>p<number>f<number>"
      re <- "^r(\\d+)i(\\d+)p(\\d+)f(\\d+)$"
      ok <- grepl(re, members)
      if (!all(ok)) return(paste(members, collapse = ", "))  # fallback: raw join

      m <- regmatches(members, regexec(re, members))
      df <- do.call(rbind, lapply(m, function(x) c(r = as.integer(x[2]), i = x[3], p = x[4], f = x[5])))
      df <- as.data.frame(df, stringsAsFactors = FALSE)
      df$r <- as.integer(df$r)

      # Group by (i,p,f)
      key <- paste(df$i, df$p, df$f, sep = "_")
      groups <- split(df, key)

      parts <- lapply(groups, function(g) {
        runs <- format_r_runs(g$r)
        sprintf("%s(i%sp%sf%s)", runs, g$i[1], g$p[1], g$f[1])
      })
      paste(unlist(parts), collapse = ", ")
    }

    # ------------------------------------------------------------
    # Build one-or-more LaTeX rows for a given SMILE
    # - If different sectors use different member sets, we print multiple rows
    # - In each row we only fill the sectors that belong to that member set; others are "--"
    # ------------------------------------------------------------
    get_smile_rows <- function(model_name) {
      sector_keys <- names(df)[2:ncol(df)]  # sector columns in your table

      # For each sector: list of member IDs used by this SMILE ("" if none)
      sector_members <- lapply(sector_keys, function(k) {
        tab <- ListSMILE_rip[[k]]
        if (is.null(tab)) return(character(0))
        as.character(tab[tab[,1] == model_name, 2])
      })
      names(sector_members) <- sector_keys

      # Make a grouping key per sector: sorted members joined by "|"
      member_keys <- vapply(sector_members, function(v) {
        if (!length(v)) "" else paste(sort(unique(v)), collapse = "|")
      }, character(1))

      # Group sectors by identical member set (skip empty)
      groups <- split(sector_keys, member_keys)
      groups <- groups[names(groups) != ""]

      rows <- character(0)
      if (!length(groups)) {
        # No members anywhere for this SMILE -> single empty row
        empty_vals <- paste(rep("--", length(sector_keys)), collapse = " & ")
        return(paste0(model_name, " & ", empty_vals, " \\\n"))
      }

      for (gkey in names(groups)) {
        secs_in_group <- groups[[gkey]]

        # Member string shown next to the SMILE name for this row
        members_vec <- unlist(sector_members[secs_in_group], use.names = FALSE)
        member_string <- compact_members(members_vec)

        # Cell values: mean (max, min) only for sectors in this group; "--" elsewhere
        vals <- sapply(sector_keys, function(sk) {
          if (!(sk %in% secs_in_group)) return("--")
          tab <- ListSMILE_rip[[sk]]
          x <- suppressWarnings(as.numeric(tab[tab[,1] == model_name, 3]))
          x <- x[!is.na(x)]
          if (!length(x)) return("--")
          paste0(round(mean(x), 2), " (", round(max(x), 2), ", ", round(min(x), 2), ")")
        })

        rows <- c(rows, paste0(model_name, " (", member_string, ") & ",
                              paste(vals, collapse = " & "), " \\\\\n"))

      }
      rows
    }

    # ------------------------------------------------------------
    # Print the SMILE block
    # - Keep main SMILEs first, then others alphabetically
    # ------------------------------------------------------------
    mainSMILEs <- c("CanESM5","MIROC6")
    SMILElistOrdered <- sort(unique(unlist(SMILElist)))
    SMILElistOrdered <- c(intersect(mainSMILEs, SMILElistOrdered),
                          setdiff(SMILElistOrdered, mainSMILEs))

    for (model in SMILElistOrdered) {
      for (line in get_smile_rows(model)) cat(line)
    }
  }





  # =========================
  # End LaTeX table
  # =========================
  cat("\\hline\n")
  cat("\\end{tabular}\n")
  cat("\\end{center}\n")
  cat("\\caption{XXXXXXXXXX}\n")
  cat("\\label{table_SMILEs}\n")
  cat("\\end{table}\n")
}

# END ##########################################################################






################################################################################
# START FIGURES
{
  add_panel_letter <- function(letter,
                              side = NA, adj = 0, line = NA, font = NA,
                              family_letter = "DejaVuSans",
                              family_default = "Helvetica",
                              cex=1) {
          
          # switch to the lettering font
          par(family = family_letter)
          
          # draw the bold letter in top-left
          mtext(letter, side = side, adj = adj, line = line, font = font, cex=cex)
          
          # restore default font immediately
          par(family = family_default)
        }




  jpeg(file=paste(directoryIMG,"/ExtendedDataFigure9_FigureS_crossSectorCorrelation",".jpeg",sep=""),
      width=2*widthPerPanel,
      height=2*widthPerPanel,
      units="px",res=RESpng,
      quality = 100)
  {
    par(family = "Helvetica")   # add this to follow Nature guidelines on font

    corrMethod="pearson"
      
    # Function needed for plotting the pairs
    upper.panel<-function(x, y){
      
      y_lim <- range(y, na.rm = TRUE)  # Get the y-axis limits
      x_lim <- range(x, na.rm = TRUE)  # Get the x-axis limits

      dataAllSectors <- as.matrix(df_sorted_alphabetically[,2:(Nsectors+1)])

      

      iSectorX <- which(sapply(1:ncol(dataAllSectors), function(i) identical(dataAllSectors[, i], x)))
      iSectorY <- which(sapply(1:ncol(dataAllSectors), function(i) identical(dataAllSectors[, i], y)))

      print(c(iSectorX,iSectorY))



      # ADD lines of thresholds used in the two sectors to selct the worst-cases
      # print("Here color for sectors used is same way across sectors: bad cases are always those with high f METRIC for all sectors, so it is all the same across sectors")
      #
      thHighX=quantile(x,thValHigh[[iSectorX]],na.rm=TRUE,type=8)
      thHighY=quantile(y,thValHigh[[iSectorY]],na.rm=TRUE,type=8)
      #
      usr <- par("usr")
      rect(xleft = thHighX, 
          ybottom = thHighY, 
          xright = usr[2],  # Always align with the right edge
          ytop = usr[4],    # Always align with the top edge
          col = t_col("red", perc = 65), 
          border=NA,
          lwd = 1)
      #
      # Sector X
      abline(v = thHighX, col = t_col("red", perc = 65), lwd = 1, lty = 1)
      #
      # Sector Y
      abline(h = thHighY, col = t_col("red", perc = 65), lwd = 1, lty = 1)


      # ADD lines that are based only on models that are simultaneously available in both considered sectors, so as to better understand if there is potential for concurrent extremes
      x_bothAvailable=x[which(is.finite(x) & is.finite(y))]
      y_bothAvailable=y[which(is.finite(x) & is.finite(y))]
      thHighX_bothAvailable=quantile(x_bothAvailable,thValHigh[[iSectorX]],type=8)#,na.rm=TRUE)
      thHighY_bothAvailable=quantile(y_bothAvailable,thValHigh[[iSectorY]],type=8)#,na.rm=TRUE)
      #
      # Sector X
      abline(v = thHighX_bothAvailable, col = t_col("grey40", perc = 65), lwd = 1, lty = 1)
      #
      # Sector Y
      abline(h = thHighY_bothAvailable, col = t_col("grey40", perc = 65), lwd = 1, lty = 1)


      # ---- NUMERIC LABELS INSTEAD OF DOTS ----
      idx_both  <- which(is.finite(x) & is.finite(y))
      idx_xonly <- which(is.finite(x) & !is.finite(y))
      idx_yonly <- which(!is.finite(x) & is.finite(y))

      cex_main <- 0.5
      cex_edge <- 0.4




      # Main points (both finite): numbers at (x,y)
      if (length(idx_both)) {
        text(x[idx_both], y[idx_both], labels = model_ids[idx_both], cex = cex_main)
      }

      # x-only: put numbers slightly below the panel at their x
      if (length(idx_xonly)) {
        y_edge <- min(y_lim) - 0.011 * diff(y_lim)
        text(x[idx_xonly], rep(y_edge, length(idx_xonly)),labels = model_ids[idx_xonly], cex = cex_edge, col = "grey")
      }

      # y-only: put numbers slightly left of the panel at their y
      if (length(idx_yonly)) {
        x_edge <- min(x_lim) - 0.011 * diff(x_lim)
        text(rep(x_edge, length(idx_yonly)), y[idx_yonly],labels = model_ids[idx_yonly], cex = cex_edge, col = "grey")
      }



      
      
      # Correlation between poitns that are available across both sectors
      # Printed on the corner only if it is significant (alpha here 0.05)
      ifinite=which(is.finite(x) & is.finite(y))
      cor_test <- cor.test(x[ifinite], y[ifinite], method = corrMethod)
      cor_value <- round(cor_test$estimate, 2)
      p_value <- cor_test$p.value
      
      # Format correlation for legend: bold if significant
      cor_label <- if (p_value < 0.05) {
        bquote(.(cor_value))
      } else {
        " "
      }
      
      legend("topleft",inset = c(-0.10, -0.03),# to move the locaiton a bit!
              legend = cor_label, 
              col=NA,
              cex=0.7,
              bty = "n")

    }

    labelsSectors

    # ---- pairs() using the same sorted data ----
    pairs(df_sorted_alphabetically[,2:(Nsectors+1)],
          lower.panel = NULL,
          labels = labelsSectors,
          upper.panel = upper.panel)
    
  }
  dev.off()





  # FIGURE TO COMPARE SECTORS TO ISIMIP
  formatImage="png"
  RESpng=600
  widthPerPanel=2102.1
  heightPerPanel=1624.35
  fractionPalette=0.2
  i_ISIMIPmodels=list()
  jpeg(file=paste(directoryIMG,"/ExtendedDataFigure10_FigureS_crossSector_ISIMIP",ssp,".jpeg",sep=""),
        width=Nsectors*widthPerPanel*0.6,
        height=1*heightPerPanel+heightPerPanel*(1-fractionPalette),
        units="px",res=RESpng,
        quality = 100)
  {
    par(family = "Helvetica")   # add this to follow Nature guidelines on font

    quartetto <- rep(1:Nsectors, times = 3)

    nf <- layout(matrix(c(quartetto), 
                        nrow=3, byrow=TRUE),
                heights=c(
                  heightPerPanel*(1-fractionPalette),
                  heightPerPanel*fractionPalette,
                  heightPerPanel*(1-fractionPalette)))
    
    for(iSector in 1:Nsectors)
    {
      
      YLAB=YLABisimip[[iSector]]
    
      MARminiPlot=c(3,0,3.3,5)
      par(mar=MARminiPlot) 
      
      # value[[iSector]] contains the value of each model (with only single ens member) for a given sector
      x=rep(1,length(value[[iSector]]))
      y=value[[iSector]]
      extra=0.08*(max(y)-min(y)) #***
      yincludingSMILEs=y
      #
      nameVariable <- sub("_.*", "", ListSectors[iSector])
      if(nameVariable=="pr" | nameVariable=="fwi" | nameVariable=="tasmax" | nameVariable=="tos") YLIM=c(min(c(min(yincludingSMILEs)-0.4*extra)),max(yincludingSMILEs)+2.0*extra)
      if(nameVariable=="mrso") YLIM=c(min(c(0,min(yincludingSMILEs)-0.4*extra)),max(yincludingSMILEs)+2.0*extra)


      
      plot(x,y,ylim=YLIM,xlim=c(0.57,1.05),
          xlab="",
          ylab="",
          xaxt="n",
          yaxt="n",
          main="",type="n",bty="n",yaxs="i")
      
      if(iSector==1) add_panel_letter("           a", side = 3, adj = 0, line = 0.5, font = 2)
      if(iSector==2) add_panel_letter("           b", side = 3, adj = 0, line = 0.5, font = 2)
      if(iSector==3) add_panel_letter("           c", side = 3, adj = 0, line = 0.5, font = 2)
      if(iSector==4) add_panel_letter("           d", side = 3, adj = 0, line = 0.5, font = 2)
      if(iSector==5) add_panel_letter("           e", side = 3, adj = 0, line = 0.5, font = 2)
      if(iSector==6) add_panel_letter("           f", side = 3, adj = 0, line = 0.5, font = 2)


      
      
      axis(4, at = c(min(pretty(y))-100,pretty(y),max(pretty(y))+100))
      mtext(YLAB, side = 4, line = 2.4,cex=0.8)
      #
      widthLine=0.07
      val=2.2
      #
      multipleLines=function(x,y,lwd,col){for(i in 1:length(x)) lines(c(x[i]-widthLine/2, x[i]+widthLine/2), c(y[i], y[i]), lwd = lwd, col=col)}
      #
      colSingleModels="grey40"
      colStoryLow=4
      colStoryHigh="red"

      thLow=quantile(y,thValLow[[iSector]],type=8)
      thHigh=quantile(y,thValHigh[[iSector]],type=8)
      iStoryLow=which(y<thLow)
      iStoryHigh=which(y>thHigh)

      # Here color for sectors used is same way across sectors: bad cases are always those with high f METRIC for all sectors, so it is all the same across sectors

      value[[iSector]][iStoryLow]
      thLow

      value[[iSector]][iStoryHigh]
      thHigh
      print(c(max(value[[iSector]][iStoryLow]),min(value[[iSector]][iStoryHigh])))

      
      rect(xleft=1-widthLine/val, ybottom=min(value[[iSector]][iStoryLow]), xright=1+widthLine/val, ytop=max(value[[iSector]][iStoryLow]), col = t_col(colStoryLow, perc = 65), border = NA)
      #
      rect(xleft=1-widthLine/val, ybottom=min(value[[iSector]][iStoryHigh]), xright=1+widthLine/val, ytop=max(value[[iSector]][iStoryHigh]), col = t_col(colStoryHigh, perc = 65), border = NA)
      #
      colMDbase="grey"
      rect(xleft=1-widthLine/val, ybottom=max(value[[iSector]][iStoryLow]), xright=1+widthLine/val, ytop=min(value[[iSector]][iStoryHigh]), col = t_col(colMDbase, perc = 55), border = NA)
      


      mtext(paste("",DeltaTwarming,"°C",sep=""), side = 1, line = -0.35, at = 1, cex = 0.7, adj = 0.5, las = 1,padj = 1)
      

      # Plotting ISIMIP models
      i_ISIMIPmodels[[iSector]]=c(which(substr(ListModels[[iSector]],1,9)=="GFDL-ESM4"),
                        which(substr(ListModels[[iSector]],1,12)=="IPSL-CM6A-LR"),
                        which(substr(ListModels[[iSector]],1,13)=="MPI-ESM1-2-HR"),
                        which(substr(ListModels[[iSector]],1,10)=="MRI-ESM2-0"),
                        which(substr(ListModels[[iSector]],1,11)=="UKESM1-0-LL"))
      x=rep(1,length(value[[iSector]][i_ISIMIPmodels[[iSector]]]))
      y=value[[iSector]][i_ISIMIPmodels[[iSector]]]
      multipleLines(x,y,lwd=1,col=colSingleModels)

      
        

      # Write the name of the models
      {
        y=value[[iSector]][i_ISIMIPmodels[[iSector]]]
        x <- x[1:length(i_ISIMIPmodels[[iSector]])]
        labels <- unlist(ListModels[[iSector]])[i_ISIMIPmodels[[iSector]]]
        orderY=order(y)
        y=y[orderY]
        x=x[orderY]
        labels=labels[orderY]

        # Function to adjust names that are overlapping due to similar y-values
        adjust_y <- function(y) {
          adjusted_y <- y
          for(i in 2:length(y))
          {
            rangeTooNear=(YLIM[2]-YLIM[1])/65
            rangeTooNear=(YLIM[2]-YLIM[1])/45
            # The second is because if the shift I apply is too large then the next does not shift and the order in the lables appear to be chnged, so it is a secutiry check.
            if(abs(adjusted_y[i] - adjusted_y[i-1]) < rangeTooNear | adjusted_y[i] < adjusted_y[i-1]) adjusted_y[i] <- adjusted_y[i-1] + rangeTooNear*1.2  # Adjust the shift value as needed
          }
          adjusted_y
        }
        # Adjust the y-values to avoid overlap
        y_opt <- adjust_y(y)
        # Plot the text with adjusted y-values
        text(x-widthLine/2.3, y_opt, labels, cex = 0.8, pos = 2,col=1)




      }


      if(iSector==1)
      {
        legend("topright",
              c("ISIMIP models",
                "High impact-driver models", 
                "Low impact-driver models"), 
              col=c(colSingleModels,t_col(colStoryHigh, perc = 75),t_col(colStoryLow, perc = 75),1), 
              pch=c(19,15,15),
              pt.cex=c(NA,1,1),
              lty=c(1,NA,NA),
              lwd=c(1,NA,NA),
              cex=0.85)
      }


    } 
    
    
  }
  dev.off()

}
# END ##########################################################################


