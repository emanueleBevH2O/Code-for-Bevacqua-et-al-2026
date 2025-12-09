#!/bin/bash

# run via ./start_finalRscripts_allsectors_014.5.sh

# Load necessary modules
module load GCC/12.2.0  OpenMPI/4.1.4 R ncview CDO/2.2.2

# Define R scripts
scriptCommon="/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/analysis_multipleSectors_014.5_v2.R"



# Define input variables 
DeltaTwarming_Main=2 
List_DeltaTwarming_Auxiliary=(2.5 3 4) # () # <- This can also be set to () if the wamring levels 2.5 3 4 were already run before and the interest is, for exmaple, in final plots for DeltaTwarming_Main=2 
#
ssp585="ssp585"
ssp245="ssp245"; run_ssp245=true #false # This runs only for level of 2 degree for checking that results are similar to ssp585 [it can be set to false otherwise]


function run_scriptCommon {

    # The first argument if this function is 'nameVariable'
    local nameVariable="$1"
    echo "Name variable: $nameVariable"

    local pids=()

     echo "NOTE: for precip, the very first time, ssp585 with warming=2 has to run first, otherwise it gets stuck when I use mask with thresholdPR_Pclim"
     
    # Start case: DeltaTwarming=2 with ssp="ssp245" (it has to run before DeltaTwarming_Main and ssp585, because this is needed in those (DeltaTwarming_Main and ssp585) plots)
    if [ "$run_ssp245" = true ]; then
      echo "1: Start run_ssp245 $nameVariable"
      ssp=$ssp245
      Rscript --vanilla "$scriptCommon" $DeltaTwarming_Main $ssp $nameVariable >/dev/null 2>&1 &
      pids+=($!)  
    fi
    

    # Start cases: List_DeltaTwarming_Auxiliary (it has to run before DeltaTwarming_Main and ssp585, because this is needed in those (DeltaTwarming_Main and ssp585) plots)
    if [ "${#List_DeltaTwarming_Auxiliary[@]}" -gt 0 ]; then
      echo "2: Start List_DeltaTwarming_Auxiliary $nameVariable"
      for DeltaTwarming in "${List_DeltaTwarming_Auxiliary[@]}"; do
          ssp=$ssp585
          Rscript --vanilla "$scriptCommon" $DeltaTwarming $ssp $nameVariable >/dev/null 2>&1 &
          pids+=($!)
      done
    fi

    # Wait for all background jobs to complete (if there were anny, that is if pid is longer than zero)
    if [ ${#pids[@]} -gt 0 ]; then
        for pid in "${pids[@]}"; do
            wait $pid
        done
    fi




    echo "3: Start DeltaTwarming_Main with ssp585 $nameVariable"
    ssp=$ssp585
    Rscript --vanilla "$scriptCommon" $DeltaTwarming_Main $ssp $nameVariable >/dev/null 2>&1 &
    wait
    echo " ------------------------------ Finished all runs for $nameVariable"
}




# Run the scripts in parallel
run_scriptCommon 'pr' & #echo "NOTE: for pr, the very first time, ssp585 with warming=2 has to run first, otherwise it gets stuck when using mask with thresholdPR_Pclim, so basically one can run things twice for pr. 
run_scriptCommon 'mrso' & 
run_scriptCommon 'fwi' & 
run_scriptCommon 'tos' &
run_scriptCommon 'tasmax' & 

# Wait for all background processes to finish
wait
echo "All four jobs finished"


# # Re-run precipitation (ensures all figures come out when running things the very very first time (otehrwise not needed, and can also be commented here) 
# (It is needed only the very very first time to create and store [001_infoMask_...] for the [DeltaTwarming==2 & ssp=="ssp585"] case, then this is used for all other cases.
run_scriptCommon 'pr' &
wait






# Start script that produces Extended Data Table 1 and 2, as well as ExtendedDataFigure9 and ExtendedDataFigure10
echo "Start script for combined figures across sectors"
Rscript --vanilla /home/bevacqua/globalStorylines/ccc_crossSectorialCorrelation/crossSectorialCorrelation_014.5_v2.R







echo "End of everything"
