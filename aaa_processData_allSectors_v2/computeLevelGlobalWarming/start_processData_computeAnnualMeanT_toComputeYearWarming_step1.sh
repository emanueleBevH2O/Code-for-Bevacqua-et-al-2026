#!/bin/bash

# This script starts the file to derive annual time series of global mean temperature for individual models

# Define the combinations of variables
combinations=(
  "var=tas timeRes=Amon ssp=ssp585"
  "var=tas timeRes=Amon ssp=ssp245"
)

# Submit job for each combination of variables
for combination in "${combinations[@]}"; do
  eval "$combination"
  
  # Print the values of var, timeRes, and ssp
  echo "var: $var"
  echo "timeRes: $timeRes"
  echo "ssp: $ssp"
  
  # Create a unique job name
  job_name="job_WL_${var}_${timeRes}_${ssp}"

  # Submit job using the defined variables
  sbatch --job-name="/work/bevacqua/$job_name" --output="/work/bevacqua/$job_name.out" /home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/computeLevelGlobalWarming/processData_computeAnnualMeanT_toComputeYearWarming_step1_003.1.sh "$var" "$timeRes" "$ssp"

  echo ""
done