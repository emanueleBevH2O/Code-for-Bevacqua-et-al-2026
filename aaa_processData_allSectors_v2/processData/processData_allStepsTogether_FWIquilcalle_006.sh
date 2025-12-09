#! /bin/bash
#SBATCH -J mhm_exe
#SBATCH -o ./%x-%j.log
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=1
#SBATCH -t 0-15:00:00
#SBATCH --mem-per-cpu=10G


# This script processes FWI and derives the base statistics of relevance for next analyses.
# FWI is handled different from other CMIP variables as it is already avaialble online as annual max values.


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
# The output will be based on aggregationOUT scale - output file name will have info on aggregationOUT and saved in the folder with original timeResIN.

module load GCC/12.2.0  OpenMPI/4.1.4 R ncview CDO/2.2.2

MAX_JOBS=25 #maximum numbers of jobs I allow to submit in parallel



# Create and empty file where to write potential models that will be removed due to missing years in check below
# If the file remains empty, it means no models will have been removed!
dirOUT_CDOcheckFile="/home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/processData"
OUTPUT_CDOcheckFile="z_removedFilesByCDO_${var}_${ssp}_${aggregationOUT}.txt"
# Create (or clear if it already exists) the output file
rm -f "${dirOUT_CDOcheckFile}/${OUTPUT_CDOcheckFile}"
> "${dirOUT_CDOcheckFile}/${OUTPUT_CDOcheckFile}" # Create an empty file (truncate if it exists)




dir_fwi_downloadedData="/data/compoundx/cmip6/processed/fwixx_originalDataQuilcalle"








# Selection of models and ripf
{
  # Select only the models that are availble both for historical and ssp
  # Then identify available rifp
  {
    mkdir -p /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}
    cd /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}
    rm -f /home/bevacqua/temporaryFolder_${var}_${timeResIN}_${ssp}/*
    
    if [ "$var" == "fwi" ]; then
        folder1=${dir_fwi_downloadedData}  #/*historical*
        folder2=${dir_fwi_downloadedData}  #/*${ssp}*

        # Get a list of subfolders in the first folder
        ls "$folder1" | grep "historical" > temp1.txt
        ls "$folder2" | grep "${ssp}" > temp2.txt

        # Mantain only model name 
        # Extract only the model names from temp1.txt (for historical files) and from temp2.txt (for ssp files)
        sed -i 's/^fwixx_ann_//; s/_historical.*$//' temp1.txt
        sed -i "s/^fwixx_ann_//; s/_${ssp}.*$//" temp2.txt

        # Remove duplicate model names in each file
        sort -u temp1.txt -o temp1.txt
        sort -u temp2.txt -o temp2.txt

        # Use comm command to find the common subfolders in all 5 folders
        tempList=(temp1.txt temp2.txt)
    else
        echo "The case for '$var' is not yet developed. Stopping execution."
        exit 1
    fi
    #
    # Initialize with the first file
    common_folders=$(sort "${tempList[0]}")
    #
    # Iterate over the remaining files
    for temp_n in "${tempList[@]:1}"; do
        echo $temp_n
        common_folders=$(comm -12 <(echo "$common_folders") <(sort "$temp_n"))
    done
    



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
      
        if [ "$var" == "fwi" ]; then
            ls "$folder1" | grep "${model}_historical" > temp1.txt
            ls "$folder2" | grep "${model}_${ssp}" > temp2.txt

            #Mantain only enbsemble member name
            sed -i 's/.*historical_//; s/_g025.*$//' temp1.txt
            sed -i "s/.*${ssp}_//; s/_g025.*$//" temp2.txt
            
            tempList=(temp1.txt temp2.txt)
        else
            echo "The case for '$var' is not yet developed. Stopping execution."
            exit 1
        fi      
      #
      # Initialize with the first file
      ripf=$(sort "${tempList[0]}")
      #
      # Iterate over the remaining files
      for temp_n in "${tempList[@]:1}"; do
          #echo $temp_n
          ripf=$(comm -12 <(echo "$ripf") <(sort "$temp_n"))
      done
      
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

        dirIN_historical="${dir_fwi_downloadedData}/"
        dirIN_ssp="${dir_fwi_downloadedData}/"
        G="g025" 
        
        expA="historical"
        expB=${ssp}
        dirOUTbase="/data/compoundx/cmip6/processed/${expA}_${expB}_temporary/${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}"
        mkdir -p "$dirOUTbase"
        rm -rf $dirOUTbase/*




        fileBase=${var}_${timeResIN}_${model}_${expA}_${expB}_${ripf}_${G}
        
        if [[ "$aggregationOUT" == "1daymean_yearmax" ]]; then
            
            # I first ensure that I select data until 2014 and after 2015 from histoircal and ssp, respectively.
            #
            cdo selyear,1800/2014 $dirIN_historical/fwixx_ann_${model}_historical_${ripf}_${G}.nc $dirOUTbase/fwixx_ann_${model}_historical_${ripf}_${G}_selectedUntil2014.nc
            cdo selyear,2015/2200 $dirIN_ssp/fwixx_ann_${model}_${ssp}_${ripf}_${G}.nc $dirOUTbase/fwixx_ann_${model}_${ssp}_${ripf}_${G}_selectedFrom2015.nc

            # Then merge them
            cdo mergetime $dirOUTbase/fwixx_ann_${model}_historical_${ripf}_${G}_selectedUntil2014.nc $dirOUTbase/fwixx_ann_${model}_${ssp}_${ripf}_${G}_selectedFrom2015.nc $dirOUTbase/${fileBase}_temporaryMERGED.nc
            rm -f $dirOUTbase/fwixx_ann_${model}_historical_${ripf}_${G}_selectedUntil2014.nc $dirOUTbase/fwixx_ann_${model}_${ssp}_${ripf}_${G}_selectedFrom2015.nc

            # The annual maximum is already the output of the dataset of Quilcalle et al. – Just as a precaution, this is recomputed (returning the same value unless for some reason more than one value per years is provided)
            cdo yearmax $dirOUTbase/${fileBase}_temporaryMERGED.nc $dirOUTbase/${fileBase}_temporaryMERGED_${aggregationOUT}.nc
            rm -f $dirOUTbase/${fileBase}_temporaryMERGED.nc

            # NOTE, here the check about whether last year is complete or not is not perfrmed as for other variables (other file) because the annual maximum is already computed in data from Quilcalle et al.

        fi

   


   

        # Compared to data of other sectos, no regridding is needed here as data are already regridded. However (1) given that data has longitude starting from zero I shift that via sollontabox so to avoid any regridding, and then (2) also simply move the file to final directory

        dirOUTfinal="/data/compoundx/cmip6/processed/${expA}_${expB}/$timeResIN/$var"
        mkdir -p "$dirOUTfinal"
        
        INP=$dirOUTbase/${fileBase}_temporaryMERGED_${aggregationOUT}.nc
        OUT=$dirOUTfinal/${fileBase}_${aggregationOUT}_regridded_v2.nc
        rm -f $OUT #rm if it exists already
       
        mv $INP $OUT
        # For consistency with other files created, I use the name fwi and not fwixx as a variable name, so I change it
        cdo chname,fwixx,fwi $OUT ${OUT}_tmp.nc
        rm -f $OUT
        mv ${OUT}_tmp.nc $OUT

        # For consistency with other files created, I use longitude from negative to positve
        cdo sellonlatbox,-180,180,-90,90 $OUT ${OUT}_tmp.nc
        rm -f $OUT
        mv ${OUT}_tmp.nc $OUT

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