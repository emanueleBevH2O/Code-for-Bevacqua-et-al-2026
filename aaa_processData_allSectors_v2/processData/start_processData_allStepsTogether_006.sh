#!/bin/bash

# This script starts the script for processing CMIP variables of different sectors and derive the base statistics of relevance for next analyses.
# Note: Generic CMIP varibles and FWI are proceesed with two different scripts (as FWI is already avaialble for annual maxima)

# Define the combinations of variables
combinations=(
  "var=mrso timeResIN=Lmon ssp=ssp585 aggregationOUT=yearMean"
  "var=mrso timeResIN=Lmon ssp=ssp245 aggregationOUT=yearMean"
  "var=tos timeResIN=Omon ssp=ssp585 aggregationOUT=yearMean"
  "var=tos timeResIN=Omon ssp=ssp245 aggregationOUT=yearMean"
  "var=pr timeResIN=day ssp=ssp585 aggregationOUT=5daymean_yearmax"
  "var=pr timeResIN=day ssp=ssp245 aggregationOUT=5daymean_yearmax"
  "var=fwi timeResIN=day ssp=ssp585 aggregationOUT=1daymean_yearmax" #this variable is already downloaded as annual max, so process is less heavy here
  "var=fwi timeResIN=day ssp=ssp245 aggregationOUT=1daymean_yearmax" #this variable is already downloaded as annual max, so process is less heavy here
  "var=tasmax timeResIN=day ssp=ssp585 aggregationOUT=1daymean_yearmax"
  "var=tasmax timeResIN=day ssp=ssp245 aggregationOUT=1daymean_yearmax"
)

# Submit job for each combination of variables
for combination in "${combinations[@]}"; do
  eval "$combination"
  
  # Print the values of var, timeResIN, and ssp
  echo "var: $var"
  echo "timeResIN: $timeResIN"
  echo "ssp: $ssp"
  echo "aggregationOUT: $aggregationOUT"
  
  # Create a unique job name
  job_name="job_${var}_${timeResIN}_${ssp}_${aggregationOUT}"

  # Submit job using the defined variables
  if [ "$var" != "fwi" ]; then
    sbatch --job-name="/work/bevacqua/$job_name" --output="/work/bevacqua/$job_name.out" /home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/processData/processData_allStepsTogether_006.sh "$var" "$timeResIN" "$ssp" "$aggregationOUT"
  elif [ "$var" = "fwi" ]; then
    sbatch --job-name="/work/bevacqua/$job_name" --output="/work/bevacqua/$job_name.out" /home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/processData/processData_allStepsTogether_FWIquilcalle_006.sh "$var" "$timeResIN" "$ssp" "$aggregationOUT"
  else
      echo "Unexpected value for var: $var"
      exit 1  # Exit with error to signal an issue
  fi

done


