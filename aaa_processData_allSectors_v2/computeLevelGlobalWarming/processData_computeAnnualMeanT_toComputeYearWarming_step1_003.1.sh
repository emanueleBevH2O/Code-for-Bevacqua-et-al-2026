#! /bin/bash
#SBATCH -J mhm_exe
#SBATCH -o ./%x-%j.log
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=1
#SBATCH -t 0-12:00:00
#SBATCH --mem-per-cpu=5G


# This script derives annual time series of global mean temperature for individual models (stored as nc files)

# timeRes is time resolution of the input data to processs 
# The output will be based on AGGREGATION scale (see down yearMean) - output file name will have info on AGGREGATION and saved in the folder with original timeRes.



# Get input variables from command line arguments
var="$1"
timeRes="$2"
ssp="$3"

echo "var: $var"
echo "timeRes: $timeRes"
echo "ssp: $ssp"

module load GCC/12.2.0  OpenMPI/4.1.4 R ncview CDO/2.2.2





# Selection of models and ripf
{
  # Select only the models that are availble both for historical and ssp.
  # Then identify available rifp
  {
    mkdir -p /home/bevacqua/temporaryFolder_${var}_${timeRes}_${ssp}
    cd /home/bevacqua/temporaryFolder_${var}_${timeRes}_${ssp}
    rm -f /home/bevacqua/temporaryFolder_${var}_${timeRes}_${ssp}/*
  
    folder1=/data/db/cmip6/historical/${timeRes}/${var}
    folder2=/data/db/cmip6/${ssp}/${timeRes}/${var}

    # Get a list of subfolders in the first folder
    ls $folder1 > temp1.txt
    ls $folder2 > temp2.txt

    # Use comm command to find the common subfolders
    common_folders=$(comm -12 <(sort temp1.txt) <(sort temp2.txt))

    # Remove temporary files
    rm -f /home/bevacqua/temporaryFolder_${var}_${timeRes}_${ssp}/temp*.txt
      
    # Print the list of common folders
    echo "${common_folders[@]}"
    modelsList=${common_folders[@]}
    echo "${modelsList[@]}"


    # For each model in ${modelsList[@]}, identify ripf that are available for all of the required variables --- For each model in ${modelsList[@]}, identify a list of subfolders that is present in all of these folders
    # Write the output in a variable named ripfList
    #
    declare -A ripfList   # declare an associative array to store RIPF lists
    #
    for model in ${modelsList[@]} ; do
      # Get a list of subfolders in each of the 9 folders
      ls $folder1/$model > temp1.txt
      ls $folder2/$model > temp2.txt

      # Use comm command to find the common subfolders in all 9 folders
      ripf=$(comm -12 <(sort temp1.txt) <(sort temp2.txt))
      
      # Remove temporary files
      rm -f /home/bevacqua/temporaryFolder_${var}_${timeRes}_${ssp}/temp*.txt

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

    # Remove models that have no ripf in common across variables/scenarios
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

    
    # Check result (now all models in modelsList have at least one ripf). 
    # Not needed here, but just as a check I print the model with the highest number of members
    max_model=""
    max_ripf_count=0

    echo "Final list ###################################################################"
    for model in ${modelsList[@]}; do
        echo "$model"
        ripfCount=(${ripfList["$model"]})
        ripfCount="${#ripfCount[@]}"
        echo "Number of available ripf for $model: $ripfCount"
        echo ${ripfList["$model"]}
        echo ""
        
        # Update max_model and max_ripf_count if current model has more ripf
        if ((ripfCount > max_ripf_count)); then
            max_model="$model"
            max_ripf_count=$ripfCount
        fi
    done
    # Print model with the largest number of ripf
    echo "Model with the largest number of ripf: $max_model"
    echo "Number of available ripf for $max_model: $max_ripf_count"

  }
}

# In the case of this routine for wamirng levels via tas, I consider all available ripf. Then it is decided later which to use, depending on sector. 
for model in ${modelsList[@]}; do
    echo "$model"
    echo ${ripfList["$model"]}
    echo ""
done









  
task () {
    for ripf in ${ripfList["$model"]} ; do   

        echo "$model"
        echo "$ripf"  

        dirIN_historical="/data/db/cmip6/historical/${timeRes}/${var}/${model}/${ripf}/"
        dirIN_ssp="/data/db/cmip6/${ssp}/${timeRes}/${var}/${model}/${ripf}/"

        gn_gr=$(ls ${dirIN_historical}/ | head -n1)
        echo ${gn_gr[@]} 
        dirIN_historical="${dirIN_historical}/${gn_gr}/"
        dirIN_ssp="${dirIN_ssp}/${gn_gr}/"
        G=${gn_gr}

        expA="historical"
        expB=${ssp}
        dirOUTbase="/data/compoundx/cmip6/processed/${expA}_${expB}_temporary/${var}_${timeRes}_${model}_${expA}_${expB}_${ripf}_${G}_forWarmingLevels_v2.1"
        mkdir -p "$dirOUTbase"
        rm -rf $dirOUTbase/*




        # 1) For safety, given that some models may sometimes have some dates extra beyond 2014 in historical, 
        # which leads to replicates date when merging with ssp, and similarly some models may have some date extra in ssp, 
        # I first ensure that from the historical individual files only dates until 2014 are taken and from the ssp starting in 2015. 
        # Note: there is no need to first merge all files from historical (or from ssp) to do this selection of years (I do the 
        # selection for all individual files (also those that are the edge), which is a simple and effective way (selecting only files at the edge is not easy/convenient).
        #
        # 2) Extract mean value of interest [done here for individual files insetad than on the merged file later, to lighten process]
        #
        for file in $(ls $dirIN_historical/* ) $(ls $dirIN_ssp/* ); do
            fileCut=${file%.nc}
            fileCut=${fileCut##*/}
            echo "$fileCut"
            fileIN=$fileCut
            
            if [[ $file == *historical* ]]; then
                cdo yearmean -selyear,1800/2014 $file $dirOUTbase/${fileIN}_yearMean_temporary1.nc
                # It is fully fine here to not use the 1850 or 1851, this is not about selecting the exact range I will use later!
            elif [[ $file == *ssp* ]]; then
                cdo yearmean -selyear,2015/2200 $file $dirOUTbase/${fileIN}_yearMean_temporary1.nc
            fi
            
        done






    

        # Merge historical and ssp at the native grid
        AGGREGATION="yearMean"
        cdo mergetime $dirOUTbase/${var}_${timeRes}_${model}_*_${ripf}_${G}_*_${AGGREGATION}_temporary1.nc $dirOUTbase/${var}_${timeRes}_${model}_${expA}_${expB}_${ripf}_${G}_${AGGREGATION}_temporary2.nc
        rm -f $dirOUTbase/${var}_${timeRes}_${model}_*_${ripf}_${G}_*_${AGGREGATION}_temporary1.nc

        # Final folder for storing output
        dirOUTfinal="/data/compoundx/cmip6/processed/${expA}_${expB}/year/${var}_forWarmingLevels_v2.1"
        mkdir -p "$dirOUTfinal"

        # Spatial mean
        cdo fldmean,weights=TRUE $dirOUTbase/${var}_${timeRes}_${model}_${expA}_${expB}_${ripf}_${G}_${AGGREGATION}_temporary2.nc $dirOUTfinal/${var}_${timeRes}_${model}_${expA}_${expB}_${ripf}_${G}_${AGGREGATION}WeightedSpatialMean.nc
        rm -f $dirOUTbase/${var}_${timeRes}_${model}_${expA}_${expB}_${ripf}_${G}_${AGGREGATION}_temporary2.nc
        
        rm -rf $dirOUTbase




        
        # **CHECK**
        # Safety check: I check that there are no missing years (both at the transition between historical and ssp, and in general over 
        # long period (I check 1851-2030, as in the end I do not use 1850; and I do not check until 2100 because it is ok to 
        # eventually use a model only until the warming level for which it is available (and if avaialble it can be well before 2100)).
        # -> If there are missing years, the model is deleted.
        # Note that this check is done with the already annually averaged data (not on monthly data)
        # 
        # Note: it is fully fine here to check for the period stated below, that is here 1800, 1850 or 1851 is ok the same way for this 
        # type of check regardless of period used later for start of preindustrial period. 
        #
        expected_timesteps_2014_2015=$((2015 - 2014 + 1)) 
        expected_timesteps_1851_2030=$((2030 - 1851 + 1))
        echo $expected_timesteps_2014_2015
        echo $expected_timesteps_1851_2030
        #
        FILEcheck=$dirOUTfinal/${var}_${timeRes}_${model}_${expA}_${expB}_${ripf}_${G}_${AGGREGATION}WeightedSpatialMean.nc
        #
        time_steps_2014_2015=$(cdo -ntime -seldate,2014-01-01,2015-12-31 $FILEcheck 2>/dev/null)
        time_steps_1851_2030=$(cdo -ntime -seldate,1851-01-01,2030-12-31 $FILEcheck 2>/dev/null)
        echo $time_steps_2014_2015
        echo $time_steps_1851_2030
        #
        if [ "$time_steps_2014_2015" -ne "$expected_timesteps_2014_2015" ] || [ "$time_steps_1851_2030" -ne "$expected_timesteps_1851_2030" ]; then
            echo "Removing $FILEcheck"
            rm -rf ${FILEcheck}
        fi
        

    done
}
 






echo $ssp
echo $var
echo $timeRes

    
MAX_JOBS=20 # #maximum numbers of jobs I allow to submit in parallel (check if problematic via htop on the server). 
job_count=0
#
for model in ${modelsList[@]}; do
    echo "${model}"
    task "${model}" & #This & is what make everything in parallel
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
