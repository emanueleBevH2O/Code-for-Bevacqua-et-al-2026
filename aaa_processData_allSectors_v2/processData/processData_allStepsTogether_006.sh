#! /bin/bash
#SBATCH -J mhm_exe
#SBATCH -o ./%x-%j.log
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=1
#SBATCH -t 0-15:00:00
#SBATCH --mem-per-cpu=10G


# This script processes a CMIP variable of choice and derives the base statistics of relevance for next analyses.


# Get input variables from command line arguments
var="$1"
timeResIN="$2"
ssp="$3"
aggregationOUT="$4"
echo "var: $var"
echo "timeResIN: $timeResIN"
echo "ssp: $ssp"
echo "aggregationOUT: $aggregationOUT"

# timeResIN is time resolution of the input data to processs 
# The output will be based on aggregationOUT scale (so at different resolution) - output file name will have info on aggregationOUT and saved in the folder with original timeResIN.

module load GCC/12.2.0  OpenMPI/4.1.4 R ncview CDO/2.2.2

MAX_JOBS=25 #maximum numbers of jobs I allow to submit in parallel 




# Create and empty file where to write potential models that will be removed due to missing years in check below
# If the file remains empty, it means no models will have been removed!
dirOUT_CDOcheckFile="/home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/processData"
OUTPUT_CDOcheckFile="z_removedFilesByCDO_${var}_${ssp}_${aggregationOUT}.txt"
# Create (or clear if it already exists) the output file
rm -f "${dirOUT_CDOcheckFile}/${OUTPUT_CDOcheckFile}"
> "${dirOUT_CDOcheckFile}/${OUTPUT_CDOcheckFile}" # Create an empty file (truncate if it exists)





# Selection of models and ripf
{
  # Select only the models that are availble both for historical and ssp
  # Then identify available rifp
  {
    mkdir -p /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}
    cd /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}
    rm -f /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}/*

    folder1=/data/db/cmip6/historical/${timeResIN}/${var}
    folder2=/data/db/cmip6/${ssp}/${timeResIN}/${var}

    # Get a list of subfolders in the first folder
    ls $folder1 > temp1.txt
    ls $folder2 > temp2.txt

    # Use comm command to find the common subfolders in all 5 folders
    common_folders=$(comm -12 <(sort temp1.txt) <(sort temp2.txt))
    
    # Remove temporary files
    rm -f /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}/temp*.txt
      
    # Print the list of common folders
    echo "${common_folders[@]}"
    modelsList=${common_folders[@]}
    echo "${modelsList[@]}"


    # For each model in ${modelsList[@]}, identify ripf that are available for all of the required variables/scenarios (here the variable across two scenarios)
    # Write the output in a variable named ripfList
    #
    declare -A ripfList   # declare an associative array to store RIPF lists
    #
    for model in ${modelsList[@]} ; do
      ls $folder1/$model > temp1.txt
      ls $folder2/$model > temp2.txt

      # Use comm command to find the common subfolders in all folders
      ripf=$(comm -12 <(sort temp1.txt) <(sort temp2.txt))
      
      # Remove temporary files
      rm -f /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}/temp*.txt
      
      # Append the current model's RIPF to the ripfList variable
      echo $model
      ripfList["$model"]=$ripf
    done

    # Check result
    for model in ${modelsList[@]} ; do
      echo $model
      echo ${ripfList["$model"]}
      echo ""
    done

    # Remove models that have no ripf in common across variables/scenarios (here the variable across two scenarios)
    # Loop through the modelsList array
    for model in ${modelsList[@]}
    do
        # Check if the corresponding ripfList value is empty
        if [[ -z "${ripfList["$model"]}" ]]
        then
            # If the value is empty, remove the element from the modelsList array
            modelsList=("${modelsList[@]/$model}")

            # Also remove the corresponding element from the ripfList array
            unset ripfList["$model"]
        fi
    done

    

    # ===================== SMILE SELECTION BY THRESHOLD for number of ensmeble members =====================
    ENS_THRESHOLD=10   # <-- the ONLY parameter controlling SMILE selection

    # Count members and collect qualifying SMILE models
    declare -A ripf_counts
    selected_smile_models=()

    for model in ${modelsList[@]}; do
        ripf_arr=( ${ripfList["$model"]} )
        cnt=${#ripf_arr[@]}
        ripf_counts["$model"]=$cnt

        # Select model if it qualifies as SMILE
        if (( cnt >= ENS_THRESHOLD )); then
            selected_smile_models+=("$model")
        fi
    done

    # Quick print 
    echo "Selected SMILE models (>= ${ENS_THRESHOLD} members): ${selected_smile_models[*]}"
    

  }
}

# Select "r1i1p1f1" if available otherwise the first available
declare -A ripf_array_selected
for model in ${modelsList[@]}; do
    ripf_array=(${ripfList["$model"]})
    selected_ripf=""
    
    # Check if "r1i1p1f1" exists in the ripf_array
    if [[ " ${ripf_array[@]} " =~ "r1i1p1f1" ]]; then
        selected_ripf="r1i1p1f1"
    else
        # Pick the first available ripf
        selected_ripf="${ripf_array[0]}"
    fi
    
    ripf_array_selected["$model"]=$selected_ripf
    
    echo $model
    echo ${ripf_array_selected["$model"]}
    echo ""
done



# ===================== SMILES =====================
# For all models meeting the threshold, take ALL members
for model in "${selected_smile_models[@]}"; do
    ripf_array_selected["$model"]=${ripfList["$model"]}
done

# Final report (same style as before)
echo "Final SMILE set (>= ${ENS_THRESHOLD} members): ${selected_smile_models[*]}"
for model in ${modelsList[@]}; do
    echo "$model"
    arr=( ${ripf_array_selected["$model"]} )
    echo "member_count=${#arr[@]}"
    echo ${ripf_array_selected["$model"]}
    echo ""
done












# Task that processed the a given model  
task () {
    for ripf in ${ripf_array_selected["$model"]} ; do   

    
        echo "$model"
        echo "$ripf"  

        dirIN_historical="/data/db/cmip6/historical/${timeResIN}/${var}/${model}/${ripf}/"
        dirIN_ssp="/data/db/cmip6/${ssp}/${timeResIN}/${var}/${model}/${ripf}/"

        gn_gr=$(ls ${dirIN_historical}/ | head -n1) # select only the first available, which is ok, as it is the same in different variables/scenarios
        echo ${gn_gr[@]} 
        dirIN_historical="${dirIN_historical}/${gn_gr}/"
        dirIN_ssp="${dirIN_ssp}/${gn_gr}/"
        G=${gn_gr}

        expA="historical"
        expB=${ssp}
        dirOUTbase="/data/compoundx/cmip6/processed/${expA}_${expB}_temporary/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}"
        mkdir -p "$dirOUTbase"
        rm -rf $dirOUTbase/*




        fileBase=${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}
        
        # CASE A
        if [[ "$aggregationOUT" == "5daymean_yearmax" ]]; then
            
            # I first ensure that I select data until 2014 and after 2015 from historical and ssp, respectively.
            cdo mergetime $dirIN_historical/* $dirOUTbase/${fileBase}_temporaryMERGED_historical.nc
            cdo selyear,1800/2014 $dirOUTbase/${fileBase}_temporaryMERGED_historical.nc $dirOUTbase/${fileBase}_temporaryMERGED_historical_selectedUntil2014.nc
            rm -f $dirOUTbase/${fileBase}_temporaryMERGED_historical.nc

            cdo mergetime $dirIN_ssp/* $dirOUTbase/${fileBase}_temporaryMERGED_ssp.nc
            cdo selyear,2015/2200 $dirOUTbase/${fileBase}_temporaryMERGED_ssp.nc $dirOUTbase/${fileBase}_temporaryMERGED_ssp_selectedFrom2015.nc
            rm -f $dirOUTbase/${fileBase}_temporaryMERGED_ssp.nc

            # Then merge them
            cdo mergetime $dirOUTbase/${fileBase}_temporaryMERGED_historical_selectedUntil2014.nc $dirOUTbase/${fileBase}_temporaryMERGED_ssp_selectedFrom2015.nc $dirOUTbase/${fileBase}_temporaryMERGED.nc
            rm -f $dirOUTbase/${fileBase}_temporaryMERGED_historical_selectedUntil2014.nc $dirOUTbase/${fileBase}_temporaryMERGED_ssp_selectedFrom2015.nc

            # **CHECK**: # I take the last year in the dataset only if that last year is complete
            {
                FileToCheck=$dirOUTbase/${fileBase}_temporaryMERGED.nc
                LAST_YEAR=$(cdo showyear $FileToCheck | tr ' ' '\n' | tail -1)
                # Count number of time steps in last year
                NtimeStepsInLastYear=$(cdo -ntime -selyear,$LAST_YEAR $FileToCheck 2>/dev/null)
                
                # Daily resolution check  works pragmatically for all types of calendar and in general also when there are leap years in the Gregorian calendar
                if { [ "$timeResIN" = "day" ] && [ $NtimeStepsInLastYear -lt 360 ]; } || { { [ "$timeResIN" = "Lmon" ] || [ "$timeResIN" = "Omon" ]; } && [ $NtimeStepsInLastYear -lt 12 ]; }; then
                    echo "Removing last year $LAST_YEAR as calendar year is not complete (it has $NtimeStepsInLastYear steps despite it being a file with resolution type '$timeResIN')"
                    
                    # If the only year available is the last year, then i need to remove the file, otherwise I remove the last year
                    #
                    # Get list of available years
                    ALL_YEARS=$(cdo showyear $FileToCheck | tr ' ' '\n')
                    N_YEARS=$(echo $ALL_YEARS | wc -w) # -> count words
                    if [ $N_YEARS -eq 1 ]; then
                        echo "Only one year in $FileToCheck — removing file" # This should never happen as it is a merged file from preindustrial.
                        rm -f "$FileToCheck"
                    else
                        YEAR_BEFORE_LAST=$((LAST_YEAR - 1))
                        cdo selyear,1800/$YEAR_BEFORE_LAST $FileToCheck ${FileToCheck}_tmp && mv ${FileToCheck}_tmp $FileToCheck
                    fi
                    
                elif [ "$timeResIN" != "day" ] && [ "$timeResIN" != "Lmon" ] && [ "$timeResIN" != "Omon" ]; then
                    echo "Unsupported time resolution '$timeResIN'. Aborting."
                    exit 1
                fi
            };

            # Compute final required values (first compute 5-day mean and then the annual maxima)
            cdo timselmean,5 $dirOUTbase/${fileBase}_temporaryMERGED.nc $dirOUTbase/${fileBase}_temporaryMERGED_5daymean_temporary.nc
            cdo yearmax $dirOUTbase/${fileBase}_temporaryMERGED_5daymean_temporary.nc $dirOUTbase/${fileBase}_temporaryMERGED_${aggregationOUT}.nc
            rm -f $dirOUTbase/${fileBase}_temporaryMERGED_5daymean_temporary.nc

            rm -f $dirOUTbase/${fileBase}_temporaryMERGED.nc
        fi

        # CASE B
        if [[ "$aggregationOUT" == "yearMean" || "$aggregationOUT" == "1daymean_yearmax" ]]; then
            
            #Three steps below:

            # 1) Extract values of interest [done here before merging so to lighten process] 
            for file in $(ls $dirIN_historical/* ) $(ls $dirIN_ssp/* ); do
                fileCut=${file%.nc}
                fileCut=${fileCut##*/}
                echo "$fileCut"
                fileIN=$fileCut
                
                # Determine which CDO operator to use
                if [[ "$aggregationOUT" == "yearMean" ]]; then
                    CDO_OP="yearmean"
                elif [[ "$aggregationOUT" == "1daymean_yearmax" ]]; then
                    CDO_OP="yearmax"
                else
                    echo "Unsupported aggregation type: $aggregationOUT"
                    exit 1
                fi

                # I first ensure that I select data until 2014 and after 2015 from historical and ssp, respectively.
                if [[ $file == *historical* ]]; then
                    cdo $CDO_OP -selyear,1800/2014 $file $dirOUTbase/${fileIN}_${aggregationOUT}_temporary1.nc
                elif [[ $file == *ssp* ]]; then
                    
                    # See which is the last file (needed to define whetehr chcking if last year has to be removed) [# I check only the last file because files are always ordered alphabetically so that last file is the one with last year(s)]
                    last_ssp_file=$(ls "$dirIN_ssp"/* | sort | tail -n 1)
                    echo $last_ssp_file

                    if [[ "$file" != "$last_ssp_file" ]]; then
                        cdo $CDO_OP -selyear,2015/2200 $file $dirOUTbase/${fileIN}_${aggregationOUT}_temporary1.nc
                    elif [[ "$file" == "$last_ssp_file" ]]; then

                        # **CHECK**: # I take the last year in the dataset only if that last year is complete
                        # I check only the last file because files are always ordered alphabetically so that last file is the one with last year(s)
                        
                        echo "Last ssp file to be checked for completeness calendar year: $file"
                        FileToCheck=$file # This is correct, I check the original file here
                        LAST_YEAR=$(cdo showyear $FileToCheck | tr ' ' '\n' | tail -1)
                        NtimeStepsInLastYear=$(cdo -ntime -selyear,$LAST_YEAR $FileToCheck 2>/dev/null)

                        if { [ "$timeResIN" = "day" ] && [ $NtimeStepsInLastYear -lt 360 ]; } || { { [ "$timeResIN" = "Lmon" ] || [ "$timeResIN" = "Omon" ]; } && [ $NtimeStepsInLastYear -lt 12 ]; }; then
                            echo "Removing last year $LAST_YEAR as calendar year is not complete (it has $NtimeStepsInLastYear steps despite it being a file with resolution type '$timeResIN')"
                            echo $fileIN
                            
                            # If the only year available is the last year, then i need to remove the file, otherwise I remove the last year
                            # Get list of available years
                            ALL_YEARS=$(cdo showyear $FileToCheck | tr ' ' '\n')
                            N_YEARS=$(echo $ALL_YEARS | wc -w) # -> count words
                            if [ $N_YEARS -eq 1 ]; then
                                echo "Only one year in $FileToCheck — therefore I do not consider this file"  # This could happen in this case as I have very short individual files
                            else
                                # I consider this file, but I derive the annual statistics by removing the last available year first
                                YEAR_BEFORE_LAST=$((LAST_YEAR - 1))
                                cdo $CDO_OP -selyear,2015/$YEAR_BEFORE_LAST $file $dirOUTbase/${fileIN}_${aggregationOUT}_temporary1.nc
                            fi

                        elif { [ "$timeResIN" = "day" ] && [ $NtimeStepsInLastYear -ge 360 ]; } || { { [ "$timeResIN" = "Lmon" ] || [ "$timeResIN" = "Omon" ]; } && [ $NtimeStepsInLastYear -eq 12 ]; }; then
                            echo "File $fileIN has complete last year ($NtimeStepsInLastYear steps) for resolution type '$timeResIN' — proceeding without changes."
                            cdo $CDO_OP -selyear,2015/2200 $file $dirOUTbase/${fileIN}_${aggregationOUT}_temporary1.nc

                        elif [ "$timeResIN" != "day" ] && [ "$timeResIN" != "Lmon" ] && [ "$timeResIN" != "Omon" ]; then
                            echo "Unsupported time resolution '$timeResIN'. Aborting."
                            exit 1
                        fi
                    fi
                   

                fi

            done

            # 2) Mergetime
            cdo mergetime $dirOUTbase/${var}_${timeResIN}_${model}_*_${ripf}_${G}_*_${aggregationOUT}_temporary1.nc $dirOUTbase/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}_${aggregationOUT}_temporary2.nc
            rm -f $dirOUTbase/${var}_${timeResIN}_${model}_*_${ripf}_${G}_*_${aggregationOUT}_temporary1.nc
            
        
            # 3) Recompute max and mean to ensure having one value per year (in case of files that start in the middle of the year)  
            if [[ "$aggregationOUT" == "yearMean" ]]; then
                cdo yearmean $dirOUTbase/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}_${aggregationOUT}_temporary2.nc $dirOUTbase/${fileBase}_temporaryMERGED_${aggregationOUT}.nc
                rm -f $dirOUTbase/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}_${aggregationOUT}_temporary2.nc
            fi

            if [[ "$aggregationOUT" == "1daymean_yearmax" ]]; then
                cdo yearmax $dirOUTbase/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}_${aggregationOUT}_temporary2.nc $dirOUTbase/${fileBase}_temporaryMERGED_${aggregationOUT}.nc
                rm -f $dirOUTbase/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}_${aggregationOUT}_temporary2.nc
            fi
        fi
            



            


    # Regrid merged files
    echo "Start regridding"
    cat > $dirOUTbase/mygrid_$model_$var_$timeResIN <<EOF
gridtype = lonlat
xsize    = 144
ysize    = 72
xfirst   = -178.75
xinc     = 2.5
yfirst   = -88.75
yinc     = 2.5
EOF

 
        dirOUTfinal="/data/compoundx/cmip6/processed/${expA}_${expB}/$timeResIN/$var"
        mkdir -p "$dirOUTfinal"
        
        INP=$dirOUTbase/${fileBase}_temporaryMERGED_${aggregationOUT}.nc
        OUT=$dirOUTfinal/${fileBase}_${aggregationOUT}_regridded_v2.nc
        rm -f $OUT #rm if it exists already
        if [[ "$var" == "tos" && ($model == "CMCC-CM2-SR5" || $model == "CMCC-ESM2" || $model == "CNRM-CM6-1" || $model == "CNRM-ESM2-1" || $model == "IPSL-CM6A-LR") ]]; then
            # Because otherwise a white line is obtained when regridding, see https://code.mpimet.mpg.de/boards/1/topics/8676
            cdo remapbil,$dirOUTbase/mygrid_$model_$var_$timeResIN -selindexbox,2,361,2,293 $INP $OUT
        
        elif [[ "$var" == "mrso" && $model == "MCM-UA-1-0" ]]; then
            # Exclude first and last latitude rows (indices 1 and 80) to avoid interpolation errors at the poles.
            # These errors occur due to degenerate or irregular grid cells near the poles when using remapcon -- anyway points at the pole are not used and a visual check was performed to ensure that the result is fine. 
            cdo remapcon,$dirOUTbase/mygrid_$model_$var_$timeResIN -selindexbox,1,96,2,79 $INP $OUT

        elif [[ "$var" == "tos" && $model == "AWI-CM-1-1-MR" ]]; then
            # AWI-CM-1-1-MR has an unstructured grid; remapbil not supported
            # Use remapcon instead (which supports unstructured grids)
            cdo remapcon,$dirOUTbase/mygrid_$model_$var_$timeResIN $INP $OUT

        else
            if [[ "$var" == "pr" || "$var" == "mrso" || "$var" == "mrsos" ]]; then
                cdo remapcon,$dirOUTbase/mygrid_$model_$var_$timeResIN $INP $OUT
            else
                cdo remapbil,$dirOUTbase/mygrid_$model_$var_$timeResIN $INP $OUT
            fi
        fi
        rm -f $dirOUTbase/mygrid_$model_$var_$timeResIN $INP
        rm -rf $dirOUTbase

        





        # **CHECK**
        # For safety, I check that there are no missing years (both (1) at the transition between historical and ssp, 
        # and (2) in general over long period (as a long period, I check 1851-2030, as 1850 is not used; data is not checked until 2100 because it is ok to eventually use a model only until the warming level (which may be reached well before 2100) for which data are properly avaialble).
        # If there are missing years, the model is deleted. 
        #
        expected_timesteps_2014_2015=$((2015 - 2014 + 1)) 
        expected_timesteps_1851_2030=$((2030 - 1851 + 1))
        echo $expected_timesteps_2014_2015
        echo $expected_timesteps_1851_2030
        #
        FILEcheck=$OUT
        #
        time_steps_2014_2015=$(cdo -ntime -seldate,2014-01-01,2015-12-31 $FILEcheck 2>/dev/null)
        time_steps_1851_2030=$(cdo -ntime -seldate,1851-01-01,2030-12-31 $FILEcheck 2>/dev/null)
        echo $time_steps_2014_2015
        echo $time_steps_1851_2030
        #
        if [ "$time_steps_2014_2015" -ne "$expected_timesteps_2014_2015" ] || [ "$time_steps_1851_2030" -ne "$expected_timesteps_1851_2030" ]; then
            echo "Removing $FILEcheck"
            rm -rf ${FILEcheck}

            # Write a file name to the output file
            echo "${FILEcheck} (expected: ${expected_timesteps_2014_2015}/${expected_timesteps_1851_2030}, actual: ${time_steps_2014_2015}/${time_steps_1851_2030})" >> "${dirOUT_CDOcheckFile}/${OUTPUT_CDOcheckFile}"

        fi




    done
}









echo $ssp
echo $var
echo $timeResIN
echo $aggregationOUT


job_count=0
#
for model in ${modelsList[@]}; do
    echo "${model}"
    task "${model}" & 
    (( job_count++ ))

    if (( job_count == MAX_JOBS )); then
        wait
        job_count=0
    fi
done 
# Wait for all background processes to finish
wait
echo "All models processed"

exit 0