#!/usr/bin/env Rscript

# This script runs the main analyses of the manuscript and produces all figures (apart from two figures that are produced via script in folder ccc)

# It is launched via the start start_finalRscripts_allsectors_014.5.sh
# It can alternatively be started manually via Rscript --vanilla /home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/analysis_multipleSectors_014.5_v2.R 2 "ssp585" 'nameVariable'


# General NOTES
# - In the following, "Variable" refers to the CMIP varibale used in the analysis. 
# - In the code, storyline and (extreme) global climate outcome are used interchangiably.
# - Data are in lists as data[[iModel]][[exp]][[iFile]], where:
# ---- iModel is the index of the model (note that, for SMILEs, multiple ensemble members from the same model take multiple model indicies).
# ---- exp can be 1 or 2 (1 for preindustrial and 2 for the conditions at higher warming levels)
# ---- iFile is always equal to 1 (so not relevant in this script) 






args = commandArgs(trailingOnly=TRUE)
# test if there is at least one argument: if not, return an error                                    
if (length(args) < 3) {
  stop("ERROR rscript passing arguments", call.=FALSE)
}
DeltaTwarming=as.numeric(args[1])
ssp=as.character(args[2])
nameVariable=as.character(args[3])

print(paste("DeltaTwarming=",DeltaTwarming))
print(paste("ssp=",ssp))
print(paste("nameVariable=",nameVariable))




print(c(Sys.time()))

# Libraries
library(ncdf4)
library(ncdf4.helpers)
library(maps)
library(fields)
library(RColorBrewer)
library(zoo)



if(FALSE)
{
  nameVariable="tos"
  nameVariable="fwi"
  nameVariable="tasmax"
  nameVariable="pr"
  nameVariable="mrso"

  DeltaTwarming=2 #4
  ssp="ssp245"
  ssp="ssp585"
}



# The warming levels for which the multimodel mean is inspected
List_DeltaTwarming_Auxiliary=c(2.5,3,4)



# DEFINITION General aspects and thresholds for individual sectors
{
  if(nameVariable=="fwi")
  {
    mask="Forests"
    nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    day_Amon_Lmon="day"
    subsetFileName="_annualMaxima"
    #
    # Thresholds used to define extreme climate outcomes
    thValLow=0.12
    thValHigh=0.88
  }
  if(nameVariable=="pr")
  {
    mask="PopulatedArea"
    nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    fractionPopThreshold=0.90 # To define highly populated area
    day_Amon_Lmon="day"
    subsetFileName=paste("_annualMaxima","_methodPopulationFraction",fractionPopThreshold,sep="")
    #
    # Thresholds used to define extreme climate outcomes
    thValLow=0.08
    thValHigh=0.92
  }
  if(nameVariable=="mrso")
  {
    mask="CropRegions"
    nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    TextremeMarginal=5 #years
    day_Amon_Lmon="Lmon"
    subsetFileName=paste("_TextMarg",TextremeMarginal,"yrs",sep="")
    #
    # Thresholds used to define extreme climate outcomes
    thValLow=0.08
    thValHigh=0.92 
  }
  if(nameVariable=="tasmax")
  {
    mask="LowIncomeCountries"
    nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    day_Amon_Lmon="day"
    subsetFileName="_annualMaxima"
    #
    # Thresholds used to define extreme climate outcomes
    thValLow=0.08
    thValHigh=0.92
  }
  if(nameVariable=="tos")
  {
    mask="Fisheries"
    nameExperiment=paste(nameVariable,"_",mask,sep="")
    #
    TextremeMarginal=10 #years
    day_Amon_Lmon="Omon"
    subsetFileName=paste("_TextMarg",TextremeMarginal,"yrs",sep="")
    #
    # Thresholds used to define extreme climate outcomes
    thValLow=0.08
    thValHigh=0.92
  }
}
#
directorySaveOut=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/savedOutputR_",nameExperiment,sep="")
directorySaveOutTemperature="/home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/computeLevelGlobalWarming/savedOutputR_v2.1"





# Derive list of models (those processed through the previous bash scripts via CDO in folder aaa)
{
  directoryData=paste("/data/compoundx/cmip6/processed/historical_",ssp,"/",day_Amon_Lmon,"/",nameVariable,"/",sep="")
  files=list.files(path = directoryData, pattern = "_v2\\.nc$") #selecting files ending with v2.nc
  ListModels=unlist(lapply(files, function(x) strsplit(x, "_")[[1]][3])) #Select third word
  AllInfoVariable=unlist(lapply(files, function(x) paste(strsplit(x, "_")[[1]][3:7], collapse = "_"))) #select first 3-7 words
  files
  length(ListModels)
  ListModelsVariable=ListModels
  filesVariable=files
}





# DEFINITION: These are the main SMILEs used in Figure 1 (other SMILEs are used in Extended Data Figure only; see Methods)
mainSMILEs=c("CanESM5","MIROC6")


# Window of warming: load information on when +ΔT warming is reached (obtained from previous bash script via CDO)
{
  library(session)
  tryCatch({

    # Define the reference pre-industrial period (consistent with that used to compute global warming levels)
    preindustrialPeriod=c(1851,1900)
    LengthFutureWindow=30 # in years
    
    restore.session(file=paste(directorySaveOutTemperature,
                               "/003_output_YearWithPlus",DeltaTwarming,"degree",
                               "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                               "_LengthFutureWindow",LengthFutureWindow,
                                "_ssp",ssp,
                                "_yearstart_v2.1.Rdata",sep=""))
  }, error=function(e){})
  
  # Quick check
  cbind(unlist(ListModelsTas),unlist(yearStartWindowPlusXdeg),unlist(warmingSelected))  
  yearStartWindowPlusXdeg
  AllInfoTas=unlist(lapply(filesTas, function(x) paste(strsplit(x, "_")[[1]][3:7], collapse = "_"))) #select first 3-7 words
}




# Use for the analyses only models of the Variable for which both the following are respected:
# - I do have the same file as the tas file used to derive the Window of the global warming level (model and ensemble member) 
# - the year of the Window of the global warming level is not NA (it can be NA if e.g., the warming level is not reached or the data for past starts after 1851 (as outputted by previous routine that computed warming levels))
# 
{
  ListModelsVariableSelected=list()
  filesVariableSelected=list()
  ListyearStartWindowPlusXdegSelected=list()
  
  # NOTE: Not relevant in the match whether there is or not a match in the grid type between tas and the Variable analysed for the sector (gn, gr, ...), 
  # so this information on the grid is removed from the Info when looking for match in data file.
  #
  library(stringr)
  
  # Remove grid suffixes from tas metadata (gn, gr, gr1, gr2, ...)
  AllInfoTas=str_remove(AllInfoTas, c("gn"))
  AllInfoTas=str_remove(AllInfoTas, c("gn"))
  AllInfoTas=str_remove(AllInfoTas, c("gr1"))
  AllInfoTas=str_remove(AllInfoTas, c("gr1"))
  AllInfoTas=str_remove(AllInfoTas, c("gr2"))
  AllInfoTas=str_remove(AllInfoTas, c("gr2"))
  AllInfoTas=str_remove(AllInfoTas, c("gr"))
  AllInfoTas=str_remove(AllInfoTas, c("gr"))
  AllInfoTas

  # Remove grid suffixes from Variable metadata (gn, gr, gr1, gr2, ...)
  AllInfoVariable=str_remove(AllInfoVariable, c("gn"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gn"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gr1"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gr1"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gr2"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gr2"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gr"))
  AllInfoVariable=str_remove(AllInfoVariable, c("gr"))
  if(nameVariable=="fwi") AllInfoVariable=str_remove(AllInfoVariable, c("g025")) # Added for FWI
  AllInfoVariable
  
  # Loop through all models and find the matching files
  for(iModelVariable in 1:length(ListModelsVariable))
  {
    iMatchTas=which(AllInfoTas==AllInfoVariable[iModelVariable])
    
    if(length(iMatchTas==1))
    {
      ListModelsVariableSelected[iModelVariable]=ListModelsVariable[iModelVariable]
      filesVariableSelected[iModelVariable]=filesVariable[iModelVariable]
      ListyearStartWindowPlusXdegSelected[iModelVariable]=yearStartWindowPlusXdeg[[iMatchTas]]
    }
    else {
       print(length(iMatchTas==1))
       print(paste("This model not considered: ",ListModelsVariable[iModelVariable]))
       print(paste("This model not considered: ",AllInfoVariable[iModelVariable]))
    }
  }
  # Remove NULL entries that arise from unmatched models (between Variable and tas)
  if(length(which(sapply(ListModelsVariableSelected, is.null)))>0) ListModelsVariableSelected=ListModelsVariableSelected[-which(sapply(ListModelsVariableSelected, is.null))]
  if(length(which(sapply(filesVariableSelected, is.null)))>0) filesVariableSelected=filesVariableSelected[-which(sapply(filesVariableSelected, is.null))]
  if(length(which(sapply(ListyearStartWindowPlusXdegSelected, is.null)))>0) ListyearStartWindowPlusXdegSelected=ListyearStartWindowPlusXdegSelected[-which(sapply(ListyearStartWindowPlusXdegSelected, is.null))]
  
  # Remove potential models for which there is file but the future warming-window year is NA 
  iNATas=which(is.na(unlist(ListyearStartWindowPlusXdegSelected)))
  if(length(iNATas)>0)
  {
    print(paste("These model(s) not considered (NA): ",ListModelsVariableSelected[c(iNATas)]))
    ListModelsVariableSelected=ListModelsVariableSelected[-c(iNATas)]
    filesVariableSelected=filesVariableSelected[-c(iNATas)]
    ListyearStartWindowPlusXdegSelected=ListyearStartWindowPlusXdegSelected[-c(iNATas)]
  }
}
ListModelsVariableSelected
filesVariableSelected
ListyearStartWindowPlusXdegSelected

ListModels=ListModelsVariableSelected
filesSelected=filesVariableSelected


## Identify indicies of single ensemble member of each model to use in main analysis.
{
  # Extract SMILEs (i.e., models with multiple ensemble members)
  SMILElist=unique(unlist(ListModels[duplicated(ListModels)]))
  SMILElist
  
  # Identify indicies of single ensemble member of each model to use in main analysis.
  iSingleEnsembleMember=list()
  for(iModel in 1:length(unique(ListModels)))
  {
    model=unique(ListModels)[iModel]
    iSingleEnsembleMember[[iModel]]=which(unlist(ListModels)==model)
    if(length(iSingleEnsembleMember[[iModel]]) > 1) 
    {
      print("SMILE CASE")
      RIPFall=unlist(lapply(filesSelected, function(x) strsplit(x, "_")[[1]][6]))

      iSingleEnsembleMember[[iModel]]=which(unlist(ListModels)==model & RIPFall=="r1i1p1f1")
      if(length(which(unlist(ListModels)==model & RIPFall=="r1i1p1f1")) < 1)
      {
        print("It looks for the first available if r1i1p1f1 is not available") 
        #stop()
        #break()
        iSingleEnsembleMember[[iModel]]=which(unlist(ListModels)==model)[1]
      }
    }
  }
  iSingleEnsembleMember=unlist(iSingleEnsembleMember)
  print("Final models")
  unlist(ListModels)[iSingleEnsembleMember]
  length(iSingleEnsembleMember)
}



# Define indicies for preindustrial (1) and future conditions (2).
ListEXP=1:2





##################################################################################################################################
#### START Reading the data of the main CMIP Variable used for defining conditions for the specific sector of interest 
{
  # Containers for data and dates per model and experiment
  data=list()
  date=list()

  # Sector-specific spatial information 
  landLogicalExtended=list()


  # Loop over all models of the sector-specific Variable
  for(iModel in 1:length(ListModelsVariableSelected))
  { 
    print("")
    model=ListModels[iModel]
    print(model)
        
    data[[iModel]]=list()
    date[[iModel]]=list()
    
    
    # Reading CMIP Variable (e.g. pr, mrso, fwi, tasmax, tos)
    {
      nc <- nc_open(paste(directoryData,filesVariableSelected[iModel],sep=""), readunlim=FALSE )
      #print(nc)

      # Extract time 
      dateDataU=nc.get.time.series(nc)
      
      # Extract long/lat
      long=ncvar_get(nc, "lon")
      lat=ncvar_get(nc, "lat")
      
      #names(nc$var)
      nameVariable=nameVariable
      dataU=ncvar_get(nc, nameVariable)#names(nc$var))

      # Convert from Kelvin to °C when reading tas / tasmax
      if(nameVariable=="tasmax" | nameVariable=="tas") dataU=dataU-273.15
      
      dim(dataU)
      nc_close(nc)
      

      
      # Ensure longitude domain is [-180,180] (needed for consistency)
      if(length(which(long>180))>0)
      {
        
        # Adjusting longitudes from [0,360] to [-180,180] and rotating data accordingly. 
        {
          longOriginal=long
          
          Llong=length(long)
          vect <- which(long>180)
          Lvect=length(vect)
          dataUnew=dataU*NA

          for( it in 1:length(dateDataU))
          {
            dataUnew[1:Lvect,,it]=dataU[vect,,it]
            dataUnew[((Lvect+1):Llong),,it]=dataU[(1:(min(vect)-1)),,it]
          }
          
          #print("...")
          vect <- which(long>180)
          long[vect] <- -(360-long[vect])
          longNew=long*NA
          longNew[1:Lvect]=long[vect]
          longNew[((Lvect+1):Llong)]=long[(1:(min(vect)-1))]
          
          long=longNew
          dataU=dataUnew
        }

      }
      
      length(long)
      length(lat)
      length(dateDataU)
      dim(dataU)

      ## Special case fisheries sector
      ## Only for the fisheries sector, the spatial mask representing the sector is defined (below) here (for computational reasons or efficiency), for other sectors it is defined later. 
      if(nameVariable=="tos") 
      {

        # READ FISHERIES
        allModelsHaveSameLongLat=TRUE # All models have always same grid in the case of this paper (so allModelsHaveSameLongLat=TRUE) as models are regridded befofehand, so no need to execute the following multiple times. This is done only for first model. 
        if( (allModelsHaveSameLongLat==TRUE & iModel==1) | allModelsHaveSameLongLat==FALSE)
        {
          long=long
          lat=lat

          # Read EEZ fisheries regions (data downloaded from: https://www.marineregions.org/downloads.php#unioneezcountry
          library(shapefiles)
          #eez=read.shp("/home/bevacqua/globalStorylines/ddd_dataMasks/EEZ_land_union_v2_201410/EEZ_land_v2_201410.shp")# older version
          eez=read.shp("/home/bevacqua/globalStorylines/ddd_dataMasks/EEZ_land_union_v3_202003_fisheries/EEZ_Land_v3_202030.shp")
          
          
          # Reading the individual regions
          region=list()
          for(iRegion in 1:length(eez$shp))
          {
            region[[iRegion]]=list()
            region[[iRegion]]$name=""
            region[[iRegion]]$long=eez$shp[[iRegion]][[8]]$X
            region[[iRegion]]$lat=eez$shp[[iRegion]][[8]]$Y
          }
            
            
            
          ## Deal with regions that extend across 180° longitude:
          ## These regions are divided into two regions (one with positive and one with negative longitutes)
          {
            for(iRegion in 1:length(eez$shp))
            {
              if((max(region[[iRegion]]$long)-min(region[[iRegion]]$long)) == 360)
              {
                print(range(region[[iRegion]]$long))
                

                # Negative longitudes become a new region
                i2=which(region[[iRegion]]$long < 0)
                #print(length(i2))
                iRegionNew=length(region)+1
                region[[iRegionNew]]=list()
                region[[iRegionNew]]$name=""
                region[[iRegionNew]]$long=region[[iRegion]]$long[i2]
                region[[iRegionNew]]$lat=region[[iRegion]]$lat[i2]
                
                
                # Positive longitudes remain in the original region
                i1=which(region[[iRegion]]$long > 0)
                #print(length(i1))
                region[[iRegion]]$long=region[[iRegion]]$long[i1]
                region[[iRegion]]$lat=region[[iRegion]]$lat[i1]            
              }
            }

            # Sanity check: no region should span the full 360° anymore
            for(iRegion in 1:length(region))
            {
              if((max(region[[iRegion]]$long)-min(region[[iRegion]]$long)) == 360) # > 200) also leads to no print
              {
                print(range(region[[iRegion]]$long))
              }

            }
          }


          
          
          # Identify indicies of locations that are part of the fisheries regions
          { 
            coord=expand.grid(x = long, y = lat)
            coord=data.frame(long=coord$x,lat=coord$y)  
            ilong_ilat_indexVector=list()
            library(sp)
            for(iRegion in 1:length(region))
            {
              inside=point.in.polygon(point.x=coord$long, point.y=coord$lat, pol.x=region[[iRegion]]$long, pol.y=region[[iRegion]]$lat)
              
              ilong_ilat_indexVector[[iRegion]]=which(inside!=0)
              #evaluate matrix here: m[ilong_ilat_indexVector]
            }
            # Unique set of fisheries grid cells
            ilong_ilat_indexVector=unique(unlist(ilong_ilat_indexVector))
          }


        }
        
        # Retain locations where tos is not NA (below check again across all models)
        ilong_ilat_landNAlocations=which(!is.na(dataU[,,1]))
        ilong_ilat_indexVector_Good=intersect(ilong_ilat_indexVector,ilong_ilat_landNAlocations)


        
        # Removing locations aroun N and S Poles as mentioned in the Methods. This is done in a way to obtain similar removed areas to Cheung et al. (https://www.science.org/doi/full/10.1126/sciadv.abh0895).
        ilong_ilat_land_nonPolarLocations=which(coord$lat <= 71 & coord$lat >= -60)
        
        # Add locations over Europe
        iADD=which(coord$lat <= 75 & coord$lat >= -60 & coord$long > -80 & coord$long < 55)
        ilong_ilat_land_nonPolarLocations=unique(c(ilong_ilat_land_nonPolarLocations,iADD))

        # Add locations over Canada
        iADD=which(coord$lat <= 73 & coord$lat >= -60 & coord$long > -180 & coord$long < -100)
        ilong_ilat_land_nonPolarLocations=unique(c(ilong_ilat_land_nonPolarLocations,iADD))

        # Restrict to non-polar locations
        ilong_ilat_indexVector_Good=intersect(ilong_ilat_indexVector_Good,ilong_ilat_land_nonPolarLocations)

        
      }

      
      
      
      
      # Extract and store the final time slices to analyse (exp=1: preindustrial, exp=2: +ΔT)
      #
      {
        for(exp in ListEXP)
        {
          data[[iModel]][[exp]]=list()
          
          iFile = 1 # NOTE IMPORTANT: always 1 in this script; iFile index is kept for compatibility with previous scripts where this could vary for SMILEs (in this script SMILEs are simply considered across various iModel indicies).
          data[[iModel]][[exp]][[iFile]]=list()
          
          if(exp==1) # exp = 1: preindustrial baseline period
          {
            iSELyears=which(as.numeric(substr(dateDataU,1,4)) >= preindustrialPeriod[1] & 
                              as.numeric(substr(dateDataU,1,4)) <= preindustrialPeriod[2])
            
            if(length(iSELyears)!=(1+preindustrialPeriod[2]-preindustrialPeriod[1])) 
            {
              print(dateDataU)
              print(length(iSELyears))
              print("Problem with length data in preindustrial")
              stop()
            }
          }
          if(exp==2) # exp = 2: future +ΔT warming window (LengthFutureWindow years)
          {
            listSelectedearsAtPlusXdeg=(ListyearStartWindowPlusXdegSelected[[iModel]]):(ListyearStartWindowPlusXdegSelected[[iModel]]+LengthFutureWindow-1)
            iSELyears=which(as.numeric(substr(dateDataU,1,4)) >= min(listSelectedearsAtPlusXdeg) &
                              as.numeric(substr(dateDataU,1,4)) <= max(listSelectedearsAtPlusXdeg))
            
            if(length(iSELyears)!=(1+max(listSelectedearsAtPlusXdeg)-min(listSelectedearsAtPlusXdeg))) 
            {
              print(length(iSELyears))
              print("Problem with length data in warmer world")
              stop()
            }
          }
      
          # Store time series and data slice
          date[[iModel]][[exp]]=dateDataU[iSELyears]
          data[[iModel]][[exp]][[iFile]]$Variable=dataU[,,iSELyears]
        }
      }
      
    }


    # Sector-specific land/ocean mask (this is specifically relevant for mrso and tos, which have data only on land and ocean, respectively)
    {

      if(nameVariable=="mrso") 
      {
        # Soil moisture is already on land only (so points with NA values in mrso are excluced as they are on ocean; below this is used to define landLogicalExtended 
        # as the common area where all models have data. (Note: excluding also constant-zero points was tested, resulting in a virtually *identical* final mask/results below, 
        # but the NA option was kept as zero soil moisture can occur at certain land points in some models).
        landLogicalExtended[[iModel]]=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*0+1
        landLogicalExtended[[iModel]][which(is.na(data[[iModel]][[exp]][[iFile]]$Variable[,,1]))]=FALSE
        landLogicalExtended[[iModel]][which(!is.na(data[[iModel]][[exp]][[iFile]]$Variable[,,1]))]=TRUE
        landLogical=NA
      }

      if(nameVariable=="tos")
      {
        # Select locations based on ilong_ilat_indexVector_Good  (fisheries locations with no NA values, 
        # with the NA part taken into account above when defining ilong_ilat_indexVector_Good )
        landLogicalExtended[[iModel]]=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*0+1
        landLogicalExtended[[iModel]][-c(ilong_ilat_indexVector_Good)]=FALSE
        landLogicalExtended[[iModel]][ilong_ilat_indexVector_Good]=TRUE
        landLogical=NA
      } 

    }



  } # end loop over models
  #
  #
  if(nameVariable=="mrso") 
  {
    # Define a common land area, i.e. in following analyses only grid points where all models have data are considered. 
    landLogicalExtendedSum=landLogicalExtended[[1]]
    for(i in 2:length(landLogicalExtended)) landLogicalExtendedSum=landLogicalExtendedSum+landLogicalExtended[[i]]
    landLogicalExtended=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*0+1
    landLogicalExtended[which(landLogicalExtendedSum<length(ListModelsVariableSelected))]=FALSE
    landLogicalExtended[which(landLogicalExtendedSum==length(ListModelsVariableSelected))]=TRUE

    # Although these following points are mostly already removed as not all models have data there, 
    # to enforce a strict and transparent criterion, remove all grid points in Antarctica, Greenland and Iceland
    {
      # Antarctica
      landLogicalExtended[,which(lat < -60)]=0
      
      # Greenland
      ## ---- BOX 1: west Greenland ----
      i_long1 <- which(long >= -73 & long < -50)
      i_lat1  <- which(lat  >= 74  & lat  < 85)
      landLogicalExtended[i_long1, i_lat1] <- 0

      ## ---- BOX 2: central Greenland ----
      i_long2 <- which(long >= -57 & long < -30)
      i_lat2  <- which(lat  >= 57  & lat  < 85)
      landLogicalExtended[i_long2, i_lat2] <- 0

      ## ---- BOX 3: east / northeast Greenland ----
      i_long3 <- which(long >= -30 & long <= -10)
      i_lat3  <- which(lat  >= 62  & lat  <= 85)
      landLogicalExtended[i_long3, i_lat3] <- 0

      image.plot(long,lat,landLogicalExtended)
      map(add=TRUE,interior=F,resolution = 1,lwd=1,col=2)
    }
  }
  #
  #
  if(nameVariable=="tos")
  {
    # Define a common fisheries area, i.e. in following analyses only grid points where all models have data (all models have data is accounted for in loop above) in fisheries are considered.
    landLogicalExtendedSum=landLogicalExtended[[1]]
    for(i in 2:length(landLogicalExtended)) landLogicalExtendedSum=landLogicalExtendedSum+landLogicalExtended[[i]]
    landLogicalExtended=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*0+1
    landLogicalExtended[which(landLogicalExtendedSum<length(ListModelsVariableSelected))]=FALSE
    landLogicalExtended[which(landLogicalExtendedSum==length(ListModelsVariableSelected))]=TRUE

    # The final spatial mask used for computing the f METRIC (this is the base for the mask of the fisheries sector, which is later computed as [iFisheriesSelectedRegion=which(landLogicalNotExtended==1)]
    landLogicalNotExtended=landLogicalExtended
  }
}
#### END












##################################################################################################################################
#### START Defining the spatial mask needed for computing the f METRIC (used later in "COMPUTATION METRIC FOR DERIVING STORYLINES")
#  - fwi    → forests
#  - pr     → highly-populated grid points
#  - mrso   → crop regions
#  - tasmax → low-income countries
#  - tos    → fisheries (NOTE: Fisheries were insetad defined in previous block above (for computational reasons or efficiency)).
#
{
  if(nameVariable=="fwi") # Definition of the forested area
  {

    # Reading the forest step by step only if the final file is not available yet 
    # The final file is saved the first time it is created so that the very final mask (binary) can be attached to 
    # the published code (to increase transparency for this sector as input data is obtained via LC-CCI user tool)


     caseForest="default"
     #caseForest="referee"
    
    file=paste("/home/bevacqua/globalStorylines/ddd_dataMasks/ForestSavedFinalMask",
                  "/001_ForestSavedFinalMask",
                  "_caseForest",caseForest,
                  "_v2.Rdata",sep="")      
    fileExist <- file.exists(file)
    if(!fileExist)
    {   
      # For each year in dataset, grid points where forest is the dominat species are defined by summing densities all tree species and all non tree classes, and comparing the two
      # Then, forest grid poitns are defined as those where forest is the dominant species all the years 
      # (A test to check robusteness of result to definition was performed; see Methods)
      ClassMajorityForest_YEAR=list()
      yearListForest=2000:2019
      for(YEAR in yearListForest)
      {
        print(YEAR)

        if(YEAR<=2015) file_path <- paste("/data/compoundx/anand/PCV/data/CCI-LC/ESACCI-LC-L4-LCCS-Map-300m-P1Y-aggregated-0.250000Deg-",YEAR,"-v2.0.7cds.nc",sep="")
        if(YEAR>2015) file_path <- paste("/data/compoundx/anand/PCV/data/CCI-LC/ESACCI-LC-L4-LCCS-Map-300m-P1Y-aggregated-0.250000Deg-",YEAR,"-v2.1.1.nc",sep="")

        nc <- nc_open(file_path, readunlim=FALSE)
        summary(nc$var)

        # Extract coordinate information
        longMaskMetric <- ncvar_get(nc, "lon")
        latMaskMetric <- ncvar_get(nc, "lat")

        # Extract the land cover data
        classes= c("majority_class_1",
        "Tree_Broadleaf_Evergreen",
        "Tree_Broadleaf_Deciduous",
        "Tree_Needleleaf_Evergreen",
        "Tree_Needleleaf_Deciduous",
        "Shrub_Broadleaf_Evergreen",
        "Shrub_Broadleaf_Deciduous",
        "Shrub_Needleleaf_Evergreen",
        "Shrub_Needleleaf_Deciduous",
        "Natural_Grass",
        "Crops",
        "Bare_soil",
        "Water",
        "Snow_Ice",
        "Urban")

        # To double-confirm that NoData does not have anything relevant to consider anywhere
        {
          NoData=ncvar_get(nc, "NoData")
          dim(NoData)
          if(length(unique(as.vector(NoData))) > 1 | !is.nan(unique(as.vector(NoData)))) {
            print("Problem with NoData")
            break()
            stop()
          }
        }
        
        Class=list()
        for(iClass in 1:length(classes))
        {
          Class[[iClass]] <- ncvar_get(nc, classes[iClass])
        }
        
        # Close NetCDF file
        nc_close(nc)



        for(iClass in 1:length(Class))
        {
          for(j in 1:length(longMaskMetric))#varsize[1])
            {
              Class[[iClass]][j,] <-  rev(Class[[iClass]][j,])
            } 
        }
        latMaskMetric <- rev(latMaskMetric)

        

        # Setting NaN to zero (that class is set to not existing there) -- later it is shown that the sum of the densities is 1 in line with expectation.
        # This operation was confirmed by discussion with expert users (names listed in the Ackowledgement of the paper).
        for(iClass in 1:length(Class))
        {
          iNaN=which(is.na(Class[[iClass]]))
          Class[[iClass]][iNaN] <-  0
        }
        
      

        # Double-confirming here that, as expected, the sum all classes is 1 (confirming that the number is the fraction asociated with each species).
        ClassTot <- Reduce(`+`, Class[2:15], init=0)
        #
        # To confirm that sum of classes is 1 at 5 decimal number across all points
        {
          dim(ClassTot)
          if(unique(round(as.vector(ClassTot),5))!=1) {
            print("Problem with ClassTot")
            break()
            stop()
          }
        }



        # I define if forest is the dominant species where the sum of the different trees is higher than the other classes. 
        # (This may be different then simply taking all grid points where majority calass is one of the tree.)

        # Find positions of elements that include "Tree"
        i_Forest <- grep("Tree", classes)

        # Find all other positions (not including "Tree")
        i_noForest <- setdiff(seq_along(classes), i_Forest)

        # Find positions of elements that include "Bare_soil"
        i_Bare_soil <- grep("Bare_soil", classes)

        # Find positions of elements that include "Water"
        i_Water <- grep("Water", classes)

        # Exclude index 1 from both lists as the majority indx is not relevant here!
        i_Forest <- setdiff(i_Forest, 1)
        i_noForest <- setdiff(i_noForest, 1)
        i_Bare_soil <- setdiff(i_Bare_soil, 1)
        i_Water <- setdiff(i_Water, 1)
        i_Forest
        i_noForest
        i_Bare_soil
        i_Water

        ClassTot_Forest <- Reduce(`+`, Class[i_Forest], init=0)
        ClassTot_noForest <- Reduce(`+`, Class[i_noForest], init=0)
        ClassTot_Bare_soil <- Reduce(`+`, Class[i_Bare_soil], init=0)
        ClassTot_Water <- Reduce(`+`, Class[i_Water], init=0)
        
        par(mfrow=c(1,2))
        ClassMajorityForest=ClassTot_Forest*NA
        if(caseForest=="default") # Used in the paper: locations where forest is larger than all other classes
        {
          ClassMajorityForest[which(ClassTot_Forest > ClassTot_noForest)]=1
        }
        if(caseForest=="referee") # Test for referee: locations where forest covers 20% of land masses
        {
          ClassMajorityForest[which(ClassTot_Forest > 0.2*(ClassTot_Forest+ClassTot_noForest-ClassTot_Water))]=1
        }

        ClassMajorityForest_YEAR[[YEAR]]=ClassMajorityForest
      }
      ClassMajorityForest_YEAR_sum=Reduce(`+`, ClassMajorityForest_YEAR[yearListForest], init=0)
      image.plot(longMaskMetric,latMaskMetric,ClassMajorityForest_YEAR_sum)
      #
      # Defining as forest only grid poitns where all years have forest dominating
      iForestFinal=which(ClassMajorityForest_YEAR_sum==length(yearListForest))
      #
      ForestPointsFinalBinary=ClassMajorityForest_YEAR_sum*NA
      ForestPointsFinalBinary[iForestFinal]=1
      image.plot(longMaskMetric,latMaskMetric,ForestPointsFinalBinary)


      # The final spatial mask used for computing the f METRIC
      MaskMetricPoints_Binary=ForestPointsFinalBinary 
      
  
      # Save indices for later use (avoid recomputing this slow step)
      save(list = c("MaskMetricPoints_Binary", "longMaskMetric", "latMaskMetric"),
            file=file)
    }
    else
    {
      # If file already exists, simply load precomputed indices
      tryCatch({
        restore.session(file)
      }, error=function(e){})
      MaskMetricPoints_Binary
    }




  }


  if(nameVariable=="pr") # Definition of the highly populated area
  {
    if(TRUE)
    {
      library(raster)

      # SOURCE DATA (link here or follow referneces in paper):
      # Data were downloaded from here: https://sedac.ciesin.columbia.edu/data/set/gpw-v4-population-count-rev11/data-download

      # Read the ASC file
      print("resolution 0.5deg");pathBasePrecMask="/home/bevacqua/globalStorylines/ddd_dataMasks/population_GPW_v4/gpw-v4-population-count-rev11_2020_30_min_asc";file_path <- paste(pathBasePrecMask,"/gpw_v4_population_count_rev11_2020_30_min.asc",sep="")
      raster_data <- raster(file_path)
      
      

      # Extract longitude, latitude, and population data
      longMaskMetric <- seq(from = xmin(raster_data) + res(raster_data)[1]/2, 
                    to = xmax(raster_data) - res(raster_data)[1]/2, 
                    by = res(raster_data)[1])
      latMaskMetric <- seq(from = ymin(raster_data) + res(raster_data)[2]/2, 
                    to = ymax(raster_data) - res(raster_data)[2]/2, 
                    by = res(raster_data)[2])
      pop <- t(as.matrix(raster_data))  # Transpose the matrix
      popNEW=pop
      for(j in 1:length(longMaskMetric)) popNEW[j,] <-  rev(pop[j,])
      pop=popNEW
    }

    # Print the variables
    length(longMaskMetric)
    length(latMaskMetric)
    dim(pop)
    library(fields)
    image.plot(longMaskMetric,latMaskMetric,pop)
    range(pop,na.rm=TRUE)




    # Identify where fraction of population live
    {
      
      #First NA are set to zero. 
      iNA=which(is.na(pop))
      pop[iNA]=0

      # Calculate the total population
      total_pop <- sum(pop, na.rm = TRUE)
      
      # First, it is needed to sort population vector; this has to be done, rather than based on population in each grid point, based on population density of each grid point. 
      # This is because otherwise grid points with larger area will be favoured in having more population
      # So, first the area of each grid point is computed
      {
        library(geosphere)
        library(spatstat)
        areaGridPointsKM2_pop=0*pop*NA
        
        library(maps)
        dx=longMaskMetric[2]-longMaskMetric[1]
        dy=latMaskMetric[2]-latMaskMetric[1]
        for(i in 1:length(longMaskMetric))
        {
          for(j in 1:length(latMaskMetric))
          {
            {
              p <- rbind(c(longMaskMetric[i]-dx/2,latMaskMetric[j]), 
                          c(longMaskMetric[i]+dx/2,latMaskMetric[j]), 
                          c(longMaskMetric[i]+dx/2,latMaskMetric[j]+dy), 
                          c(longMaskMetric[i]-dx/2,latMaskMetric[j]+dy))# clock-wise stating from left
              # exception here only
            }
            areaGridPointsKM2_pop[i,j]=areaPolygon(p)/1000000# it gives the area in square meters, which is here converted in km2
          }
        }
      }
      pop_density=pop/areaGridPointsKM2_pop
      sorted_pop=pop[order(pop_density)]



      # Calculate the cumulative population
      cumulative_pop <- cumsum(sorted_pop)
      #plot(cumulative_pop)

      {
        # Find the grid points where the fraction of population is 0.9
        iii=min(which(cumulative_pop >= (1-fractionPopThreshold) * total_pop))
        iMatrix=which(pop >= sort(pop)[iii])

        popFractionBinary=pop*NA
        popFractionBinary[iMatrix]=1
        image.plot(longMaskMetric, latMaskMetric, popFractionBinary,main=100*fractionPopThreshold,col=c("red","red"))
        map(add=TRUE,interior=FALSE)
      }
      # I reset NA points to NA to avoid any potential issues (very unlikely to be relevant, but just for safety)
      pop[iNA]=NA
    }

    # The final spatial mask used for computing the f METRIC (however, for this precipitaiton sector, this will be slightly modfiied later again, to avoid dry points)
    MaskMetricPoints_Binary=popFractionBinary
    popFractionBinary=NA #not used anymore


  }
 

  if(nameVariable=="mrso") # Definition of the crop regions
  {
    # Read the binary matrix that provides grid points with crop regions
    {
      # Reading crop regions
      library(session)
      tryCatch({
        restore.session("/home/bevacqua/globalStorylines/ddd_dataMasks/GauppCropRegions/mask25.RData") # -> File directly at the same resolution as the grid of the analysed mrso variable
            }, error=function(e){})
      gaupp_mat_data25=mask25
    }

    
    {
      # Indices of crop-region grid cells
      ilong_ilat_indexVector=which(gaupp_mat_data25==1)

      # I remove points that are on the ocean (and for whcih not all models have data, see above)
      iLand=which(landLogicalExtended==1)
      ilong_ilat_indexVector=intersect(ilong_ilat_indexVector,iLand)
      m=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*0+1
      m[ilong_ilat_indexVector]=5

      # The final spatial mask used for computing the f METRIC
      ilong_ilat_indexVector_cropRegions=ilong_ilat_indexVector
    }

  }


  if(nameVariable=="tasmax") # Definition of the low-income coutries
  {
    
    # List of countries from: https://www.cambridge.org/core/journals/environment-and-development-economics/article/disaster-risk-climate-change-and-poverty-assessing-the-global-exposure-of-poor-people-to-floods-and-droughts/BEAFC2320176380B7B9296B60CE71BCD
    {
      # load packages
      library(sf) 
      library(osmextract)

      # Countires to be included, some names are corrected to match the name fot he used dataset
      countries <- c("Albania", "Angola", "Bangladesh", "Benin", "Bolivia", "Burkina Faso", "Burundi",
                    "Cambodia", "Cameroon", "Central African Republic", "Colombia", 
                    "Comores",#"Comoros", corrected name
                    "Ivory Coast", #Cote d'Ivoire", 
                    "Congo (Democratic Republic/Kinshasa)", #"Congo, Dem. Rep.", 
                    "Egypt",#"Egypt, Arab Rep.",
                    "Ethiopia", "Gabon", "Ghana", "Guinea", 
                    "guyana", #"Guyana", corrected (it is avaiable without capital letter) 
                    "Haiti and Dominican Republic",# "Haiti", "Dominican Republic", 
                    "Honduras", 
                    "Indonesia (with East Timor)", # "Indonesia", corrected 
                    "Jordan", "Kenya", "Kyrgyzstan", "Lesotho", "Liberia", "Madagascar",
                    "Malawi", "Mali", 
                    "Moldova",#"Moldova, Republic of", 
                    "Morocco", "Mozambique", "Namibia",
                    "Nepal", "Niger", "Nigeria", "Peru", "Philippines", "Rwanda", 
                    "Senegal and Gambia",#"Senegal",
                    "Sierra Leone", "Swaziland", "Tajikistan", 
                    "Tanzania",#"Tanzania, United Rep.", 
                    #"Timor-Leste", # (it is included in "Indonesia (with East Timor)") 
                    "Togo", "Uganda", "Zambia", "Zimbabwe")                    
                    
      # Define the second vector
      XXX <- unique(geofabrik_zones$name)
      common_elements <- countries[countries %in% XXX]
      length(common_elements)
      length(countries)

      #print("ok, non_common_elements is empty, so all countries included! No missing countries")
      non_common_elements <- setdiff(countries, XXX)
      non_common_elements
      
            
      regionToExtract=list()
      {
        iCountry=0
        for(i in 1:length(common_elements))
        {
          iCountry=iCountry+1
          regionToExtract[[iCountry]]=list()
          regionToExtract[[iCountry]]$country=common_elements[i]
          regionToExtract[[iCountry]]$region=c("all")
        }
      }
      
      
      
      region=list()
      for(iCountry in 1:length(regionToExtract))
      {
        region[[iCountry]]=list()
        
        { 
          iSubRegion=1
          {
            region[[iCountry]][[iSubRegion]]=list()
            
            # Extract coordinates
            poly_info <- geofabrik_zones[which(geofabrik_zones$name==regionToExtract[[iCountry]]$country), ]
            poly_info_coords <- as.data.frame(st_coordinates(poly_info))
            
            # Extract the region name
            my_times <- vapply(st_geometry(poly_info), function(x) nrow(st_coordinates(x)), numeric(1))
            poly_info_coords$region_name <- rep(poly_info$name, times = my_times)
            #
            #plot(poly_info_coords$X,poly_info_coords$Y)
            
            if(length(poly_info_coords$X) < 1) 
            {
              print(paste(regionToExtract[[iCountry]]$country,", region ",regionToExtract[[iCountry]]$region[[iSubRegion]]," PROBLEM"))
              print("Unexpected")
              stop()
            }
            
            region[[iCountry]][[iSubRegion]]$long=poly_info_coords$X #[i]
            region[[iCountry]][[iSubRegion]]$lat=poly_info_coords$Y #[i]
            
            df=data.frame(long=region[[iCountry]][[iSubRegion]]$long,lat=region[[iCountry]][[iSubRegion]]$lat)
            
            region[[iCountry]][[iSubRegion]]$long=df$long
            region[[iCountry]][[iSubRegion]]$lat=df$lat

            
            if(regionToExtract[[iCountry]]$country == "Morocco")
            {
              ## Remove Western Sahara manually as it is not on the maps of IPCC and Winsemius et al. despite being part of Morocco 
              ## in this dataset used here (it is the only way as the two are not separated in any way in the dataset used here)

              lat_limit=27.68
              iii_selected=which(region[[iCountry]][[iSubRegion]]$lat > lat_limit)

              region[[iCountry]][[iSubRegion]]$long=region[[iCountry]][[iSubRegion]]$long[iii_selected]
              region[[iCountry]][[iSubRegion]]$lat=region[[iCountry]][[iSubRegion]]$lat[iii_selected]              
            }


          }
        }
      }
    }


    # Selection indicies of the grid points in the regions/countries
    {      
      ilong_ilat_indexVector=list()
      for(iCountry in 1:length(region))
      {
        print(paste(100*iCountry/length(region),"% or regions processed"))
        ilong_ilat_indexVector[[iCountry]]=list()
        
        for(iSubRegion in 1:length(region[[iCountry]]))
        {
          coord=expand.grid(x = long, y = lat)
          coord=data.frame(long=coord$x,lat=coord$y)
          library(sp)
          inside=point.in.polygon(point.x=coord$long, point.y=coord$lat, pol.x=region[[iCountry]][[iSubRegion]]$long, pol.y=region[[iCountry]][[iSubRegion]]$lat)
          #
          ilong_ilat_indexVector[[iCountry]][[iSubRegion]]=which(inside!=0)
          #evaluate matrix here: m[ilong_ilat_indexVector]

          # Exception, only for Honduras, one point at its border is added. This is required otherwise the points in Honduras, 
          # which by chance fall on a bit on ocean (by chance, with the specific long/lat grid of the climate models, no other poitns on land are seected), 
          # Therefore not adding this point would lead to no points at all for Honduras when later below ensuring that no points are on water. 
          if(regionToExtract[[iCountry]]$country=="Honduras") 
          {
            addedPoints=which(coord$long==-86.25 & coord$lat==13.75)
            ilong_ilat_indexVector[[iCountry]][[iSubRegion]]=c(ilong_ilat_indexVector[[iCountry]][[iSubRegion]],addedPoints)
          }

        }
      }
      ilong_ilat_indexVector=unlist(ilong_ilat_indexVector)

    
    }

    
    # Ensure that selected points are on land
    { 
      # Identify points on land
      {
        library(sf)
        library(spData)
        points <- expand.grid(long, lat)
        pts <- st_as_sf(points, coords=1:2, crs=4326)
        #    
        ## Find which points fall over land
        ii <- !is.na(as.double(as.character(st_intersects(pts, world))))
        LAND_here=matrix(ii,length(long),length(lat))
        image.plot(long,lat,LAND_here)
      }

      ilong_ilat_indexVector=intersect(ilong_ilat_indexVector,which(LAND_here==TRUE))
    }

    # The final spatial mask used for computing the f METRIC
    iSelectedRegion=ilong_ilat_indexVector

  }


  # NOTE, Fisheries were insetad defined in previous block above (for computational reasons or efficiency).
}
#### END










# Define weights of grid points for weighted means and percentgae area in regions
weightedStats=TRUE
{
  if(weightedStats==TRUE)
  {
    library(geosphere)
    library(spatstat)
    
    # Initialise area matrix on the model grid (same dim as one Variable slice)
    areaGridPointsKM2=0*data[[1]][[1]][[1]]$Variable[,,1]*NA
    
    library(maps)
    dx=long[2]-long[1]
    dy=lat[2]-lat[1]
    
    # Loop over all grid points 
    for(i in 1:length(long))
    {
      for(j in 1:length(lat))
      {
        # Centered on grid point
        {
          p <- rbind(c(long[i]-dx/2,lat[j]+dy/2), 
                    c(long[i]+dx/2,lat[j]+dy/2), 
                    c(long[i]+dx/2,lat[j]-dy/2), 
                    c(long[i]-dx/2,lat[j]-dy/2))# clock-wise stating from left
        }
        areaGridPointsKM2[i,j]=areaPolygon(p)/1000000# it gives the area in square meters, which is here converted in km2
      }
    }
    if(length(which(is.na(areaGridPointsKM2))) >0) {stop("NA values found in areaGridPointsKM2 — aborting.")}
  }
  if(weightedStats==FALSE)
  {
    # Unweighted case: assign equal area (weight = 1) to all grid points
    library(spatstat)
    areaGridPointsKM2=0*data[[1]][[1]][[1]][[1]][,,1]+1
  }
}











##################################################################################################################################
#### START Computing statistics required to derive the f METRIC (obtained by averging such statistic across spatial mask) and generic statistics required in general for plots
{

  # NOTE: meanX_probX_mean stays for varibale measured for each of the sector (mean annualMax, probab extreme, mean), based on whcih the storyline function (f METRIC) is defined via spatialy averaging across the spatial mask


  # For soil moisture (mrso) and ocean temperature (tos) sectors, it is first needed to compute threholds and 10-yr return levels, respectively. 
  {

    if(nameVariable=="mrso")
    {
      iFile=1
      {
        TextremeMarginal=TextremeMarginal #years
        QthExtreme=1-1/TextremeMarginal # corresponding quantile level
        {
          library(abind)
          extVal=list() # will store gridpoint thresholds per model

          for(iModel in 1:length(ListModels))
          {
            print(iModel)
            extVal[[iModel]]=list()
            for(exp in 1)#ListEXP) # Only preindustrial (exp=1) is needed here for mrso
            {
              extVal[[iModel]][[exp]]=list()
              extVal[[iModel]][[exp]]$Variable=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*NA
              
              # Loop over grid points
              for(i in 1:length(long))
              {
                #print(i)
                for(j in 1:length(lat))
                {
                  # Only compute threshold where grid cell is part landLogicalExtended (where all models have data)
                  if(landLogicalExtended[i,j]==TRUE)
                  {
                    extVal[[iModel]][[exp]]$Variable[i,j]=quantile(data[[iModel]][[exp]][[iFile]]$Variable[i,j,],1-QthExtreme,type=8)
                  }
                }
              }
            }
          }
        }
      }
    }

    if(nameVariable=="tos")
    {
      iFile=1
      {
        TextremeMarginal=TextremeMarginal #years
        QthExtreme=1-1/TextremeMarginal # corresponding quantile level
        {
          library(abind)
          extVal=list()
          for(iModel in 1:length(ListModels))
          {
            print(iModel)
            extVal[[iModel]]=list()
            for(exp in ListEXP) # HERE BOTH exp are needed as the RP in both time periods is compared to build the f METRIC
            {
              extVal[[iModel]][[exp]]=list()
              extVal[[iModel]][[exp]]$Variable=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*NA
              
              # Loop over grid points
              for(i in 1:length(long))
              {
                #print(i)
                for(j in 1:length(lat))
                {
                  if(!is.na(data[[iModel]][[exp]][[iFile]]$Variable[i,j,1])) # where model has data (on ocean) -> no more stringent condition aplied so as to get values on all ocean (not only fisheries)
                  {
                    extVal[[iModel]][[exp]]$Variable[i,j]=quantile(data[[iModel]][[exp]][[iFile]]$Variable[i,j,],QthExtreme,type=8)
                  }
                }
              }
            }
          }
        }
      }
    }

  }



  # Computation of meanX_probX_mean (i.e., base statistics (mean annualMax, probab extreme, mean)) for individual models, for past and future
  # For each Variable a different meanX_probX_mean is computed
  {
    stat=list()
    for(iModel in 1:length(ListModels))
    {
      #print(paste("Model",iModel))
      print("")
      stat[[iModel]]=list()
      for(exp in ListEXP)
      {
        #print(paste("exp:",exp))
        stat[[iModel]][[exp]]=list()
        for(iFile in 1:length(data[[iModel]][[exp]]))
        {
          
          if(iFile!=1) # This should always be 1 in practice, just simple check to ensure no issues with filesVariableSelected[[iModel]]
          {
            print("Unexpected")
            stop()
          }


          print(paste("iFile: ",iFile," / ",length(data[[iModel]][[exp]])," - Model: ",iModel, " / ",length(ListModels)," - exp:",exp),sep="")
          
          stat[[iModel]][[exp]][[iFile]]=list()

          
          
          
          
          
          if(nameVariable=="fwi" | nameVariable=="pr" | nameVariable=="tasmax")
          {
            # → meanX_probX_mean = mean of the Variable over time at each grid point

            x=data[[iModel]][[exp]][[iFile]]$Variable
            stat[[iModel]][[exp]][[iFile]]$meanX_probX_mean=apply(x[,,1:dim(x)[3]],1:2, mean)
          }

          if(nameVariable=="mrso")
          {
            # → meanX_probX_mean = probability (in %) of being BELOW the precomputed soil-moisture threshold (extVal) at each grid point.

            stat[[iModel]][[exp]][[iFile]]$meanX_probX_mean=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*NA
            for(i in 1:length(long))
            {
              for(j in 1:length(lat))
              {
                if(landLogicalExtended[i,j]==TRUE) # Only across points where all models have data (land basically)
                {
                  x=data[[iModel]][[exp]][[iFile]]$Variable[i,j,]
                  L=length(x)
                  
                  stat[[iModel]][[exp]][[iFile]]$meanX_probX_mean[i,j]=100*length(which(x < extVal[[iModel]][[1]]$Variable[i,j]))/L                
                }
              }
            }
          }
          
          if(nameVariable=="tos")
          {
            # → meanX_probX_mean = return level itself at each gridpoint

            stat[[iModel]][[exp]][[iFile]]$meanX_probX_mean=data[[iModel]][[exp]][[iFile]]$Variable[,,1]*NA
            for(ilong in 1:length(long))
            {
              for(ilat in 1:length(lat))
              {
                # No condition necessairly needed, it will remain NA where no data exist in heritage from extVal
                {
                  #x=data[[iModel]][[exp]][[iFile]]$Variable[ilong,ilat,]
                  stat[[iModel]][[exp]][[iFile]]$meanX_probX_mean[ilong,ilat]=extVal[[iModel]][[exp]]$Variable[ilong,ilat]
                }
              }
            }
          }




        }
      }
    }
  }








  # Computes mean considering only one ensemble member per model
  computeMultiModelMeanAcrossSingleMembers=function(MEANstat,
                                              output=NA,
                                              exp=NA)
  {
    matrixStat=array(NA,dim=c(length(long),
                              length(lat),
                              length(data)))
    
    if(output=="MMmean")
    {
      if(exp=="delta")
      {
        for(iModel in 1:length(ListModels)) matrixStat[,,iModel]=MEANstat[[iModel]]
      }
      else#if(exp==1 | exp==2)
      {
        for(iModel in 1:length(ListModels)) matrixStat[,,iModel]=MEANstat[[iModel]][[exp]]
      }
      
      # Modified to compute mean considering only one ensemble memebr per model
      statMMmean=apply(matrixStat[,,iSingleEnsembleMember],1:2, mean)
      return(statMMmean)
    }
  }




  


  # Computation of multimodel mean of meanX_probX_mean for past and future
  #
  ListEXPpresent_future=c(1,2) # Both present and future considered
  {
    
    # As iFile is always 1, this is not runing any relevant operation
    #
    MEAN=list()
    MEAN$meanX_probX_mean=list() # -> This is simply the value of meanX_probX_mean for a given iModel (iModel represents a model run, i.e. a model-ensemble pair)
    for(iModel in 1:length(ListModels))
    {
      MEAN$meanX_probX_mean[[iModel]]=list()
      for(exp in ListEXPpresent_future) #I run this only for present climate
      {

        # THIS ROUTINE NEVER ENTERS HERE
        if(length(data[[iModel]][[exp]]) > 1)
        {
          print("This never happens in this paper")
          print("Unexpected")
          stop()
        }

        # This is always in practice the case for this paper/script (as SMILE members are analysed independently), this is just simple double-check to ensure no issues with filesVariableSelected[[iModel]]
        if(length(data[[iModel]][[exp]]) == 1)
        {
          MEAN$meanX_probX_mean[[iModel]][[exp]]=stat[[iModel]][[exp]][[iFile]]$meanX_probX_mean
        }

      }
    }
    
  
    # Multimodel mean of meanX_probX_mean during past and future period (considering one ensemble member per model)
    MMmean=list()
    for(exp in ListEXPpresent_future)
    {
      MMmean[[exp]]=list()
      MMmean[[exp]]$meanX_probX_mean=computeMultiModelMeanAcrossSingleMembers(MEAN$meanX_probX_mean,output = "MMmean",exp=exp)
    }
  }



  # Computation changes from future to past
  {
    
    # Computation of changes (deltaStat) in meanX_probX_mean from future to past
    deltaStat=list()
    for(iModel in 1:length(ListModels))
    {
      print(paste("Model",iModel))
      print("")
      deltaStat[[iModel]]=list()
      
      for(iFile in 1:length(data[[iModel]][[exp]]))            
      {
        #print(iFile)
        if(iFile!=1) # This is always in practice in this script (as SMILE members are analysed independently), this is just simple double-check to ensure no issues with filesVariableSelected[[iModel]]
        {
          print("Unexpected")
          stop()
        }
        deltaStat[[iModel]][[iFile]]=list()

        if(nameVariable=="fwi") deltaStat[[iModel]][[iFile]]$meanX_probX_mean=stat[[iModel]][[2]][[iFile]]$meanX_probX_mean-stat[[iModel]][[1]][[iFile]]$meanX_probX_mean
        if(nameVariable=="pr") deltaStat[[iModel]][[iFile]]$meanX_probX_mean=100*(stat[[iModel]][[2]][[iFile]]$meanX_probX_mean-stat[[iModel]][[1]][[iFile]]$meanX_probX_mean)/stat[[iModel]][[1]][[iFile]]$meanX_probX_mean
        if(nameVariable=="mrso") deltaStat[[iModel]][[iFile]]$meanX_probX_mean=stat[[iModel]][[2]][[iFile]]$meanX_probX_mean-stat[[iModel]][[1]][[iFile]]$meanX_probX_mean
        if(nameVariable=="tasmax") deltaStat[[iModel]][[iFile]]$meanX_probX_mean=stat[[iModel]][[2]][[iFile]]$meanX_probX_mean-stat[[iModel]][[1]][[iFile]]$meanX_probX_mean
        if(nameVariable=="tos") deltaStat[[iModel]][[iFile]]$meanX_probX_mean=stat[[iModel]][[2]][[iFile]]$meanX_probX_mean-stat[[iModel]][[1]][[iFile]]$meanX_probX_mean
      }
    }
    

    
    
    # As iFile is always 1, this is not runing any relevant operation
    #
    MEANdelta=list()
    #
    MEANdelta$meanX_probX_mean=list() # -> This is simply the value of deltaStat (of meanX_probX_mean) for a given iModel (iModel represents a model run, i.e. a model-ensemble pair)
    #
    for(iModel in 1:length(ListModels))
    {
      MEANdelta$meanX_probX_mean[[iModel]]=list() # not needed to define
      
      # THIS ROUTINE NEVER ENTERS HERE
      if(length(data[[iModel]][[exp]]) > 1)
      {
        print("This never happens in this paper")
        print("Unexpected")
        stop()
      }

      # This is always in practice the case for this paper/script (as SMILE members are analysed independently), this is just simple double-check to ensure no issues with filesVariableSelected[[iModel]]
      if(length(data[[iModel]][[exp]]) == 1)
      {
        MEANdelta$meanX_probX_mean[[iModel]]=deltaStat[[iModel]][[iFile]]$meanX_probX_mean
      }

    }
    


    # Multimodel mean of the changes in meanX_probX_mean (considering one ensemble member per model)
    MMmeanDelta=list()
    {
      MMmeanDelta$meanX_probX_mean=computeMultiModelMeanAcrossSingleMembers(MEANdelta$meanX_probX_mean,output = "MMmean",exp="delta")
    }

  }

}
#### END











##################################################################################################################################
#### START Computing the f METRIC for deriving storylines (that is, the extreme climate outcomes). 
#### This is obtained by averaging MEANdelta$meanX_probX_mean across spatial mask.
{
  if(nameVariable=="fwi" | nameVariable=="pr")
  {
    # For fwi and pr, the weather variable must be first regridded to the mask (see Methods)
    
    # Compute weights (areaGridPointsKM2_regriddedForMean) for spatial mean for the grid of the used spatial mask.
    {
      library(geosphere)
      library(spatstat)
      areaGridPointsKM2_regriddedForMean=0*MaskMetricPoints_Binary*NA
      
      library(maps)
      dx=longMaskMetric[2]-longMaskMetric[1]
      dy=latMaskMetric[2]-latMaskMetric[1]
      for(i in 1:length(longMaskMetric))
      {
        for(j in 1:length(latMaskMetric))
        {
          {
            p <- rbind(c(longMaskMetric[i]-dx/2,latMaskMetric[j]+dy/2), 
                      c(longMaskMetric[i]+dx/2,latMaskMetric[j]+dy/2), 
                      c(longMaskMetric[i]+dx/2,latMaskMetric[j]-dy/2), 
                      c(longMaskMetric[i]-dx/2,latMaskMetric[j]-dy/2))# clock-wise stating from left
          }
          areaGridPointsKM2_regriddedForMean[i,j]=areaPolygon(p)/1000000# it gives the area in square meters, which is here converted in km2
        }
      }
      if(length(which(is.na(areaGridPointsKM2_regriddedForMean))) >0) {stop("NA values found in areaGridPointsKM2_regriddedForMean — aborting.")}
    }

    # Needed for spatially weighted average across MaskMetricPoints_Binary for computing f METRIC
    # To speed up process of the spatially weighted average, here some indicies are predefined 
    {
      # Find all relevant indices where MaskMetricPoints_Binary == 1
      indices <- which(MaskMetricPoints_Binary == 1, arr.ind = TRUE)
      #length(indices)/(length(longMaskMetric)*length(latMaskMetric)) -> huge gain
      #
      # Precompute the closest grid point indices
      closestLongIdx <- sapply(longMaskMetric, function(lv) which.min(abs(long - lv)))
      closestLatIdx <- sapply(latMaskMetric, function(lv) which.min(abs(lat - lv)))
      #
      # Compute the nearest grid point only for the reallly needed points
      regrid_nearestGridPoint_onRelevantArea=function(fieldOriginal){
        regriddedForMean=MaskMetricPoints_Binary*NA
        #
        # Assign values only at relevant locations
        for (idx in 1:nrow(indices)) {
          ilong <- indices[idx, 1]
          ilat <- indices[idx, 2]
          regriddedForMean[ilong, ilat] <- fieldOriginal[closestLongIdx[ilong], closestLatIdx[ilat]]
        }
        regriddedForMean
      }
    }
    
    
    # For precipitaiton, removing dry locations from spatial mask of populated areas. 
    # Methods: "Then, only grid points where no models (among the runs employed for the 2 °C projections under SSP5-8.5) show an average Rx5day during the preindustrial period below 25 mm (5 mm/day) are retained."
    if(nameVariable=="pr")
    {

      # Removing dry locations from spatial mask 
      # I remove  grid points that are dry for at least one model. This is needed as otherwise I would treat models separately and then the mask would be model-dependent, thus it would be unclear on which mask to plot things in the end, therefore a common mask is defined here.
      # To do so, I first regrid for each model the climatological Rx5day to populated areas with nearest neighborn (nearest neighborn is also used when computing f METRIC, therefore this is consistent), then on this regridded data I look for dry locations to exclude.
      # Given I want a fixed mask for all analysses, I derive it once for (DeltaTwarming==2 & ssp=="ssp585") (see Methods)
      #
      {
        thresholdPR_Pclim=25 # Threshold defining when a location is dry. 
        #
        # Given I want a fixed mask for all analysses, I derive it for (DeltaTwarming==2 & ssp=="ssp585") (see Methods)
        if(DeltaTwarming==2 & ssp=="ssp585")
        {
          # For each model, derive the climatology regridded with nearest neighborn
          matrixStat_Zclimatology=array(NA,dim=c(length(longMaskMetric),
                                          length(latMaskMetric),
                                          length(ListModels)))
              
          for(iModel in 1:length(ListModels))
          {
            print(iModel)
            { 
              # Check that the unit is the same in all models
              #cd /data/compoundx/cmip6/processed/historical_ssp585/day/pr
              #for f in *.nc; do
              #  cdo showunit "$f"
              #done
              #
              # -> OK, all kg m-2 s-1
              iFile=1 #This is always 1!
              matrixStat_Zclimatology[,,iModel]=regrid_nearestGridPoint_onRelevantArea(stat[[iModel]][[1]][[iFile]]$meanX_probX_mean*86400*5) # + converted to mm/day and then to total mm over the 5 days
            }
          }
          # Define the grid points where none of the models are below a threhsold (so I use min operator) [e.g. if using mean instead of min, then some models with some large deltaP% in a few locations would remain]
          matrixStat_Zclimatology_multimodelMIN=apply(matrixStat_Zclimatology[,,1:length(ListModels)],1:2, min)

          # Excluding these dry points from MaskMetricPoints_Binary
          MaskMetricPoints_Binary[which(matrixStat_Zclimatology_multimodelMIN < thresholdPR_Pclim)]=NA

          tryCatch({ 
            {
              save(MaskMetricPoints_Binary,
                  file = paste(pathBasePrecMask,
                              "/001_infoMask_", DeltaTwarming, "K_info",
                              "_preindustrialPeriod", preindustrialPeriod[1], "-", preindustrialPeriod[2],
                              "_PlusXdegExp", DeltaTwarming,
                              subsetFileName,
                              "_ssp", ssp,
                              "_commonMaskNoDryAreas_thPR_Pclim",
                              thresholdPR_Pclim,
                              ".Rdata", sep = ""))
            } 
          }, error = function(e) {})
        }
        else { # Otherwise, it uses the result from (DeltaTwarming==2 & ssp=="ssp585") as stated in the Methods. 
          {
            tryCatch({
              DeltaTwarmingSAVED=2
              sspSAVED="ssp585"
              restore.session(file = paste(pathBasePrecMask,
                              "/001_infoMask_", DeltaTwarmingSAVED, "K_info",
                              "_preindustrialPeriod", preindustrialPeriod[1], "-", preindustrialPeriod[2],
                              "_PlusXdegExp", DeltaTwarmingSAVED,
                              subsetFileName,
                              "_ssp", sspSAVED,
                              "_commonMaskNoDryAreas_thPR_Pclim",
                              thresholdPR_Pclim,
                              ".Rdata", sep = ""))
            }, error=function(e){})
          }

        }
      }
      
      # Needed for spatially weighted average across MaskMetricPoints_Binary for computing f METRIC
      # To speed up process of the spatially weighted average, here some indicies are predefined
      #
      # -> This is here again (repeated from above) because the mask for precipitaiton has been modified by removing dry points.
      {
        # Find all relevant indices where MaskMetricPoints_Binary == 1
        indices <- which(MaskMetricPoints_Binary == 1, arr.ind = TRUE)
        #length(indices)/(length(longMaskMetric)*length(latMaskMetric)) -> huge gain
        #
        # Precompute the closest grid point indices
        closestLongIdx <- sapply(longMaskMetric, function(lv) which.min(abs(long - lv)))
        closestLatIdx <- sapply(latMaskMetric, function(lv) which.min(abs(lat - lv)))
        #
        # I compute the nearest grid point only for those points that I really need, all the others are useless
        regrid_nearestGridPoint_onRelevantArea=function(fieldOriginal){
          regriddedForMean=MaskMetricPoints_Binary*NA
          #
          # Assign values only at relevant locations
          for (idx in 1:nrow(indices)) {
            ilong <- indices[idx, 1]
            ilat <- indices[idx, 2]
            regriddedForMean[ilong, ilat] <- fieldOriginal[closestLongIdx[ilong], closestLatIdx[ilat]]
          }
          regriddedForMean
        }
      
      }
      
    }
    

    MEANdelta$MetricStorylines=list()
    for(iModel in 1:length(ListModels))
    {
      regriddedForMean=regrid_nearestGridPoint_onRelevantArea(MEANdelta$meanX_probX_mean[[iModel]])
      MEANdelta$MetricStorylines[[iModel]]=weighted.mean(w=areaGridPointsKM2_regriddedForMean[which(MaskMetricPoints_Binary==1)],regriddedForMean[which(MaskMetricPoints_Binary==1)],na.rm=TRUE) 
    }
  }
  if(nameVariable=="mrso")
  {
    MEANdelta$MetricStorylines=list()
    for(iModel in 1:length(ListModels))
    {
      MEANdelta$MetricStorylines[[iModel]]=weighted.mean(w=areaGridPointsKM2[ilong_ilat_indexVector_cropRegions],MEANdelta$meanX_probX_mean[[iModel]][ilong_ilat_indexVector_cropRegions],na.rm=TRUE) 
    }
  }
  if(nameVariable=="tasmax")
  {
    MEANdelta$MetricStorylines=list()
    for(iModel in 1:length(ListModels))
    {
      MEANdelta$MetricStorylines[[iModel]]=weighted.mean(w=areaGridPointsKM2[iSelectedRegion],MEANdelta$meanX_probX_mean[[iModel]][iSelectedRegion],na.rm=TRUE)
    }
  }
  if(nameVariable=="tos")
  {
    iFisheriesSelectedRegion=which(landLogicalNotExtended==1)
    MEANdelta$MetricStorylines=list()
    for(iModel in 1:length(ListModels))
    {
      MEANdelta$MetricStorylines[[iModel]]=weighted.mean(w=areaGridPointsKM2[iFisheriesSelectedRegion],MEANdelta$meanX_probX_mean[[iModel]][iFisheriesSelectedRegion],na.rm=TRUE) 
    }
  }

  # summary check
  cbind(ListModels,
        unlist(lapply(filesSelected, function(x) strsplit(x, "_")[[1]][6])),
        unlist(MEANdelta$MetricStorylines))

}
#### END








##################################################################################################################################
#### START Identification of the models associated with extreme climate oucomes (also referred to in the code as extreme storylines),
#### including derivation of the  average of the spatial field of the relevant varibale to plot across (i) best-case and (ii) worst-case models.
{

  # This is the name of the metric used to get the storylines (not relevant variables, it remains always the same)
  nameMetric="MetricStorylines"
  nameVariableToPlot="meanX_probX_mean" # -> Name of the varibale for which spatial plots are obtained


  # First plot of  f METRIC [only consider one ensemble member per model]
  plot(rep(1,length(ListModels[iSingleEnsembleMember])),unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember])


  # Derive thresholds of the f METRIC to define best-case and worst-case models (by focussing on pool of data, one member per model)
  thLow=quantile(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember],thValLow,type=8)
  thHigh=quantile(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember],thValHigh,type=8)
  

  # Identify the indicies of the best-case and worst-case models
  x=unlist(MEANdelta[[nameMetric]])
  iStoryLow=intersect(which(x<thLow),iSingleEnsembleMember)
  iStoryHigh=intersect(which(x>thHigh),iSingleEnsembleMember)
  iStoryLow
  iStoryHigh

  # Compute the average of the spatial field [nameVariableToPlot="meanX_probX_mean"] across (i) best-case and (ii) worst-case models
  matrixStat=array(NA,dim=c(length(long),
                            length(lat),
                            length(ListModels)))
  for(iModel in 1:length(ListModels)) matrixStat[,,iModel]=MEANdelta[[nameVariableToPlot]][[iModel]]
  mapHigh=apply(matrixStat[,,iStoryHigh],1:2, mean)
  mapLow=apply(matrixStat[,,iStoryLow],1:2, mean)
}
#### END








##################################################################################################################################
#### START Routines: Various Routines needed for plots etc
{

  # Relevant only for final plot at the graphical level, not relevant for any statistical computations
  regridDataBilinear=function(fieldOriginal,longOriginal,latOriginal,longNew,latNew)
  {
    library(akima)
    
    outputX=longNew
    outputY=latNew
    outputXvectorized=rep(outputX,length(outputY))
    outputYvectorized=rep(outputY[1],length(outputX))
    for(i in 2:length(outputY)) outputYvectorized=c(outputYvectorized,rep(outputY[i],length(outputX)))
    
    fieldNew <- bilinear(longOriginal,latOriginal,fieldOriginal,
                         outputXvectorized, outputYvectorized)
    fieldNew=matrix(fieldNew$z,length(outputX),length(outputY))
    return(fieldNew)
  }
  
  # Fuction for making colors transparent
  t_col <- function(color, percent = 50, name = NULL) {
    #      color = color name
    #    percent = % transparency
    #       name = an optional name for the color
    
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
  
  
  
  image.plot.OCE=function(long,lat,z,zlim=NULL,
                          main,
                          cex.main=1,
                          mainTitle.line=NA,
                          legend.lab=" ",
                          xlab="",ylab="",xaxt="n",yaxt="n",
                          longitudelim=c(-180,180), 
                          latitudelim=c(-90,90),
                          ylim=NA,
                          col,
                          doNotLeaveSpacePalette=FALSE,
                          posPalette=4,
                          plotPalette=TRUE,
                          plotOnlyPalette=FALSE,
                          fullpagePalette = FALSE,
                          drawTriangles=NULL,
                          cexPointsCoastline=0.01,
                          projectionType="+proj=moll",
                          maiPalette=c(0,0,0,0),
                          plotGrid=FALSE,colGrid=gray(0.45),#0 is dark
                          mar=c(1,0,1,0),
                          maiMainPanelAlone=NA,
                          #
                          lengthTCKlegend=NA,
                          cex.axis=1,
                          cex.legendPalette=1,
                          legend.lineDrawPalette=NA,
                          #
                          givenSpecificLimitisCoordinatesCoastlineBUG=FALSE,
                          longBUG=NA,
                          #
                          obscureLandLogicalExtended=FALSE,
                          #
                          numbersPalette=NULL, #optional vector of labels for ticks on palette axis (must correspond with at)
                          at_numbersPalette=NULL, #optional vector of positions for the labels
                          returnValuesForWritingSourceFile = FALSE  # if TRUE, return list(longitude, latitude, matrixZ) for source data file export

  )
  {    
    
    if(!is.na(ylim[1])) latitudelim=ylim
    library(oce)
    library(RColorBrewer)
    data(coastlineWorld)
    
    
    if(plotOnlyPalette==FALSE & doNotLeaveSpacePalette==FALSE) par(mar=mar)
    
    if(doNotLeaveSpacePalette==TRUE) par(mai=maiMainPanelAlone)
    
    if(is.null(zlim)) zlim=range(z,na.rm = TRUE)
    
    

    drawTrianglesLOW=FALSE
    drawTrianglesUP=FALSE
    if(is.null(drawTriangles)) drawTriangles=FALSE
    if(max(z,na.rm=TRUE) > zlim[2])
    {
      drawTriangles=TRUE
      drawTrianglesUP=TRUE
    }
    if(min(z,na.rm=TRUE) < zlim[1])
    {
      drawTriangles=TRUE
      drawTrianglesLOW=TRUE
    }
    #
    if(drawTriangles==FALSE)
    {
      drawTrianglesLOW=FALSE
      drawTrianglesUP=FALSE
    }
    
    
    
    
    if(doNotLeaveSpacePalette==FALSE)
    {
      drawPalette(zlim=zlim,
                  col=col,
                  mai=maiPalette,
                  fullpage = fullpagePalette,
                  drawTriangles = drawTriangles,drawTrianglesUP=drawTrianglesUP,drawTrianglesLOW=drawTrianglesLOW,
                  #
                  labels=numbersPalette, #optional vector of labels for ticks on palette axis (must correspond with at)
                  at=at_numbersPalette, #optional vector of positions for the labels
                  #
                  pos = posPalette,
                  plot=plotPalette,
                  cex.axis=cex.axis,
                  cex.legendPalette=cex.legendPalette,
                  zlab=legend.lab,
                  lengthTCKlegend=lengthTCKlegend,
                  legend.lineDrawPalette=legend.lineDrawPalette)
    }
    
    if(plotOnlyPalette==FALSE)
    { 
      mapPlot(coastlineWorld, 
              projection=projectionType,
              longitudelim=longitudelim, 
              latitudelim=latitudelim,
              grid=FALSE,
              drawBox = FALSE,
              axes = FALSE,
              main="",
              cex.main=cex.main)
      title(main, cex.main=cex.main, line = mainTitle.line)
      
      
      
      if(SmoothRegrid==TRUE) # If map is regridded before plot [As stated in Methods, all these steps below are carried out at the very end for the final graphical plots (none of this affects statistical computations in methodology).]
      {
        
        if(nameVariable=="mrso" | nameVariable=="tos") # the only two varibales that gave data only on land or only on ocean
        {
          # For soil moisture (nameVariable=="mrso") and fisheries (nameVariable=="tos"), only when plotting (not before to avoid potnetial issues and affecting any computation), each NA point is associated with the average of the 8 [or more by using -2+2 range] nearest grid points. 
          # So that then the bilinear regridding (done at the end only for graphical reasons) can be done without issues (baically it means that along the cost the regridding only uses data that are available without issues with NA; clean solution for visualization)
          {
            longLat <- expand.grid(long, lat)
            library(geosphere)
            for(i in 1:length(long))
            {
              for(j in 1:length(lat))
              {
                if(is.na(z[i,j]))
                {
                  # takes too long, distm(cbind(rep(long[i],dim(longLat)[1]), rep(lat[i],dim(longLat)[2])), longLat, fun = distHaversine)
            
                  iiiBox=(i-2):(i+2)
                  jjjBox=(j-2):(j+2)
                  
                  iiiBox=iiiBox[which(iiiBox>0 & iiiBox<=length(long))]
                  jjjBox=jjjBox[which(jjjBox>0 & jjjBox<=length(lat))]
                  z[i,j]=mean(z[iiiBox,jjjBox],na.rm=TRUE)
                }
              }
            }
          }
        }


        # coordinates of the regridded field
        xSuperRegrid=seq(min(long),max(long),by=resRegridLong)
        ySuperRegrid=seq(min(lat),max(lat),by=resRegridLat)
        
        z[which(is.na(z))]=-9999 # otherwise, with NA, the bilinear interpolation does not work (no impact on final maps over visualised locations, thanks to step above)
        zSuperRegrid=regridDataBilinear(fieldOriginal=z,
                                        longOriginal=long,
                                        latOriginal=lat,
                                        longNew=xSuperRegrid,
                                        latNew=ySuperRegrid)
        


        if(nameVariable=="mrso") 
        {
          # In all cases, given that I do not consider Antarctica, Greenland and Iceland in original 
          # data (this is done in a first step well above in code), I do exclude these locations also from regidded dataset
          {
            # Antarctica
            zSuperRegrid[,which(ySuperRegrid < -60)]=NA
            
            # Greenland
            ## ---- BOX 1: west Greenland ----
            i_long1 <- which(xSuperRegrid >= -73 & xSuperRegrid < -50)
            i_lat1  <- which(ySuperRegrid  >= 74  & ySuperRegrid  < 85)
            zSuperRegrid[i_long1, i_lat1] <- NA

            ## ---- BOX 2: central Greenland ----
            i_long2 <- which(xSuperRegrid >= -57 & xSuperRegrid < -30)
            i_lat2  <- which(ySuperRegrid  >= 57  & ySuperRegrid  < 85)
            zSuperRegrid[i_long2, i_lat2] <- NA

            ## ---- BOX 3: east / northeast Greenland ----
            i_long3 <- which(xSuperRegrid >= -30 & xSuperRegrid <= -10)
            i_lat3  <- which(ySuperRegrid  >= 62  & ySuperRegrid  <= 85)
            zSuperRegrid[i_long3, i_lat3] <- NA
          }

          if(plotOnlyCropRegions==FALSE) zSuperRegrid[which(pointsRegriddedLandLogical==0)]=NA
          if(plotOnlyCropRegions==TRUE) zSuperRegrid[-c(ilong_ilat_indexVector_cropRegions_Regridded)]=NA
        }
        if(nameVariable=="tos")
        {
          if(plotOnlyFisheries==FALSE) zSuperRegrid[which(pointsRegriddedLandLogical==0)]=NA
          if(plotOnlyFisheries==TRUE) zSuperRegrid[-c(ilong_ilat_indexVector_Good_Regridded)]=NA
        }
        if(nameVariable=="tasmax") 
        {
          if(plotOnlyPoorCountries==TRUE)
          {
            zSuperRegrid[-c(iSelectedRegion_Regridded)]=NA
            #
            #refining things to avoid plottting points on ocean
            zSuperRegrid[which(pointsRegriddedLandLogical==0)]=NA
          }
        }

        
        if(nameVariable=="mrso") missingColor="grey94"
        if(nameVariable=="fwi") missingColor="white"
        if(nameVariable=="pr") missingColor="white"
        if(nameVariable=="tasmax") missingColor="white"
        if(nameVariable=="tos") missingColor="grey94"
        mapImage(xSuperRegrid,ySuperRegrid,zSuperRegrid,
                 zlim=zlim,
                 col=col,
                 missingColor = missingColor)
      }
      else # no regridding
      {
        if(nameVariable=="mrso") missingColor="grey94"
        if(nameVariable=="fwi") missingColor="white"
        if(nameVariable=="pr") missingColor="white"
        if(nameVariable=="tasmax") missingColor="white"
        if(nameVariable=="tos") missingColor="grey94"
        mapImage(long, lat, z, 
                 zlim=zlim,
                 col=col,
                 missingColor = missingColor)
      }
      
      
      
      
      
      #Grid
      if(plotGrid==TRUE) mapGrid(15, 15, polarCircle=1, col=colGrid)
      
      #Border map
      mapGrid(dlongitude = 360,
              dlatitude = 180,
              longitude=c(-180,180),
              latitude=c(-90,90),
              polarCircle=1,
              col=gray(0.2),
              lwd=1)
      if(projectionType=="+proj=moll")
      {
        x=-180:180
        y=rep(89.1,length(x))
        mapLines(x,y,col=gray(0.2),lwd=1)
        x=-180:180
        y=rep(-89.1,length(x))
        mapLines(x,y,col=gray(0.2),lwd=0.8)
      }
      
      
      library(maps)
      aaa=map(interior=FALSE,plot=F,ylim=c(-90,90), wrap=c(-180,180),resolution=0)

      if(givenSpecificLimitisCoordinatesCoastlineBUG==FALSE)
      {
        mapLines(aaa[[1]],
                 aaa[[2]],
                 col=1)
      }
      if(givenSpecificLimitisCoordinatesCoastlineBUG==TRUE)
      {
        mapLines(aaa[[1]][-c(which(aaa[[1]] < longBUG[1] | aaa[[1]] > longBUG[2] ))], 
                 aaa[[2]][-c(which(aaa[[1]] < longBUG[1] | aaa[[1]] > longBUG[2] ))],
                 col=1)
      }
      


      # When requested, return the grid (longitude, latitude) and plotted field (matrixZ). This is relevant fore creating the source data file for some Figures.
      if(returnValuesForWritingSourceFile)
      {
        if(SmoothRegrid==TRUE)
        {
          return(list(longitude=xSuperRegrid,latitude=ySuperRegrid,matrixZ=zSuperRegrid))
        }
        else
        {
          return(list(longitude=long,latitude=lat, matrixZ=z))
        }
      }
      
      
    }
  }
  

  # Relevant functions for drawing triangles on left and right side of the palette when map values exceed palette range.
  # These are functions (including possible comments therein) are part of material of the oce package. 
  # IMageplotWithTiriangles
  {
    library(oce)
    {      
      PLEN <- 300 # palette has this many default levels
      
      prettyLocal <- function(x, n, digits=10)
      {
        if (is.numeric(x)) round(pretty(x, n), digits) else pretty(x, n)
      }
      
      clipmin <- function(x, min=0)
      {
        ifelse(x < min, min, x)
      }
      
      
      abbreviateTimeLabels <- function(t, ...)
      {
        if (!inherits(t, "POSIXt"))
          return(t)                     # not a time, so just return the argument
        dots <- list(...)
        if ("format" %in% names(dots$format))
          return(format(t, dots$format)) # a format was specified, so just return the argument
        t <- format(t, "%Y-%m-%d %H:%M:%S")
        n <- length(t)
        if (n < 2)
          return(t)
        year <- substr(t, 1, 4)
        ## strip years, if all the same
        for (i in 2:n) if (year[i] != year[1]) return(t)
        t <- substr(t, 6, nchar(t))
        ## strip months, if all the same
        month <- substr(t, 1, 2)
        for (i in 2:n) if (month[i] != month[1]) return(t)
        t <- substr(t, 4, nchar(t))
        ## strip seconds, if all the same
        seconds <- substr(t, nchar(t)-2, nchar(t))
        for (i in 2:n) if (seconds[i] != seconds[1]) return(t)
        t <- substr(t, 1, nchar(t)-3)
        ## strip minutes, if all the same (this may be confusing)
        minutes <- substr(t, nchar(t)-2, nchar(t))
        for (i in 2:n) if (minutes[i] != minutes[1]) return(t)
        t <- substr(t, 1, nchar(t)-3)
        return(t)
      }
      
      
      paletteCalculations <- function(separation=par('cin')[2]/2,
                                      width=par('cin')[2],
                                      pos=4,
                                      zlab, maidiff=c(0, 0, 0, 0),
                                      debug=getOption("oceDebug"))
      {
        if (!(pos %in% 1:4))
          stop("'pos' must be 1, 2, 3 or 4")
        oceDebug(debug, "paletteCalculations(separation=", separation,
                 ", width=", width, ", pos=", pos,
                 ", zlab=", if (missing(zlab)) "(missing)" else "(given)",
                 ", maidiff=c(", paste(maidiff, collapse=","), ")",
                 ", debug=", debug, ") {\n", sep="", unindent=1)
        haveZlab <- !missing(zlab) && !is.null(zlab) && sum(nchar(zlab)) > 0
        
        omar <- par('mar')
        par(mar=rep(0, 4))
        frame()
        par(mar=omar)
        par(new=TRUE)
        
        lineHeight <- par("cin")[2]  # character height in inches
        oceDebug(debug, "lineHeight: ", lineHeight, " from cin\n")
        oceDebug(debug, "par('csi'):: ", par('csi'), "\n")
        tickSpace <- abs(par("tcl")) * lineHeight # inches (not sure on this)
        textSpace <- 1.25 * (lineHeight + if (haveZlab) lineHeight else 0)
        figureWidth <- par("fin")[1]
        figureHeight <- par("fin")[2]
        oceDebug(debug, "figureWidth:", format(figureWidth, digits=2), "in\n")
        oceDebug(debug, "figureHeight:", format(figureHeight, digits=2), "in\n")
        oceDebug(debug, "tickSpace:", tickSpace, "in\n")
        oceDebug(debug, "textSpace:", textSpace, "in\n")
        pc <- list(mai0=par('mai'))
        pc$mai1 <- pc$mai0
        pc$mai1f <- pc$mai0
        pc$mai2 <- pc$mai0
        ##P <- separation + width
        P <- width
        A <- tickSpace + textSpace
        if (pos == 1) {
          ## alter top and bottom margins
          pc$mai1[1] <- A
          pc$mai1[3] <- figureHeight - P - A
          pc$mai1f[2] <- 0
          pc$mai1f[4] <- A
          pc$mai2[1] <- P + A + pc$mai0[1]
          pc$mai2[3] <- pc$mai0[3]
        } else if (pos == 2) {
          ## alter left and right margins
          pc$mai1[2] <- A
          pc$mai1[4] <- figureWidth - P - A
          pc$mai1f[4] <- 0
          pc$mai1f[2] <- A
          pc$mai2[2] <- P + A + pc$mai0[2]
          pc$mai2[4] <- pc$mai0[4]
        } else if (pos == 3) {
          ## alter top and bottom margins
          pc$mai1[1] <- figureHeight - P - A
          pc$mai1[3] <- A
          pc$mai1f[1] <- 0
          pc$mai1f[3] <- A
          pc$mai2[1] <- pc$mai0[1]
          pc$mai2[3] <- P + A + pc$mai0[3]
        } else if (pos == 4) {
          ## DEVELOPER: work here first since it's the common case
          ## alter left and right margins
          pc$mai1[2] <- figureWidth - P - A
          pc$mai1[4] <- A
          pc$mai1f[2] <- 0
          pc$mai1f[4] <- A
          pc$mai2[2] <- pc$mai0[2]
          pc$mai2[4] <- P + A + pc$mai0[4]
        } else {
          stop("pos must be in 1:4") # never reached
        }
        ## Adjust palette margins (mai1); FIXME: should this also alter mai2?
        pc$mai1 <- pc$mai1 + maidiff
        pc$mai1f <- pc$mai1f + maidiff
        oceDebug(debug, "pc$mail1: ", paste(round(pc$mai1, 2), sep=" "), "\n")
        oceDebug(debug, "pc$mailf: ", paste(round(pc$mai1f, 2), sep=" "), "\n")
        oceDebug(debug, "} # paletteCalculations\n", unindent=1)
        pc
      }
    }
    
    
    darken <- function(color, factor=1.4)
    {
      col <- col2rgb(color)
      col <- col/factor
      col <- rgb(t(col), maxColorValue=255)
      col
    }
    
    drawPalette=function (zlim, zlab = "", breaks, col, colormap, mai, cex.axis = par("cex.axis"), 
                          pos = 4, labels = NULL, at = NULL, levels, drawContours = FALSE, 
                          plot = TRUE, fullpage = FALSE, 
                          drawTriangles = FALSE,
                          drawTrianglesLOW=NA,drawTrianglesUP=NA,
                          axisPalette, 
                          tformat, debug = getOption("oceDebug"),
                          factorDarkenTriangles=1, # this has to be 1
                          lengthTCKlegend=NA,
                          doublePalette=FALSE,
                          cex.legendPalette=NA,
                          legend.lineDrawPalette=NA) #, ...) 
    {
      

      
      zlimGiven <- !missing(zlim)
      if (zlimGiven && length(zlim) != 2) 
        stop("'zlim' must be of length 2")
      if (zlimGiven && zlim[2] < zlim[1]) 
        stop("'zlim' must be ordered")
      colormapGiven <- !missing(colormap)
      oceDebug(debug, "colormapGiven =", colormapGiven, "\n")
      if (!zlimGiven && !colormapGiven) 
        plot <- FALSE
      levelsGiven <- !missing(levels)
      if (zlimGiven) 
        zlim <- range(zlim, na.rm = TRUE)
      breaksGiven <- !missing(breaks)
      pos <- as.integer(pos)
      if (!(pos %in% 1:4)) 
        stop("'pos' must be 1, 2, 3 or 4")
      if (zlimGiven) 
        oceDebug(debug, "drawPalette(zlim=c(", zlim[1], ",", 
                 zlim[2], "), zlab=", "\"", as.character(zlab), "\"", 
                 ", pos=", pos, ", drawTriangles=c(", paste(drawTriangles, 
                                                            collapse = ","), "), ...) {\n", unindent = 1, 
                 sep = "")
      else oceDebug(debug, "drawPalette() with no zlim argument\n", 
                    sep = "", unindent = 1)
      maiGiven <- !missing(mai)
      oceDebug(debug, "maiGiven =", maiGiven, "\n")
      if (maiGiven) 
        oceDebug(debug, "mai = c(", paste(mai, collapse = ","), 
                 ") = the argument, not the par() value\n")
      oceDebug(debug, "breaksGiven =", breaksGiven, "\n")
      oceDebug(debug, "fullpage =", fullpage, "\n")
      haveZlab <- !is.null(zlab) && sum(nchar(zlab)) > 0
      if (colormapGiven && !zlimGiven) {
        zlim <- colormap$zlim
        zlimGiven <- TRUE
        if (zlim[2] <= zlim[1]) 
          stop("colormap zlim values must be ordered and distinct")
      }
      zIsTime <- zlimGiven && inherits(zlim[1], "POSIXt")
      if (zIsTime) {
        zlim <- as.numeric(zlim)
      }
      oceDebug(debug, "zIsTime=", zIsTime, "\n")
      omai <- par("mai")
      oceDebug(debug, "original mai: omai=c(", paste(format(omai, 
                                                            digits = 3), collapse = ","), ")\n")
      if (!maiGiven) 
        mai <- rep(0, 4)
      pc <- paletteCalculations(maidiff = mai, pos = pos, zlab = zlab, 
                                debug = debug - 1)
      contours <- if (breaksGiven) 
        breaks
      else NULL
      if (colormapGiven) {
        breaks <- colormap$breaks
        col <- colormap$col
        breaksGiven <- TRUE
        if (!zlimGiven) 
          zlim <- range(breaks, na.rm = TRUE)
        zlimGiven <- TRUE
        breaksOrig <- breaks
        contours <- breaks
      }
      else {
        if (zlimGiven && !is.null(zlim)) {
          if (breaksGiven) {
            breaksOrig <- breaks
            contours <- breaks
          }
          else {
            zrange <- zlim
            if (missing(col)) {
              breaks <- pretty(zlim)
              contours <- breaks
            }
            else {
              if (is.function(col)) {
                breaks <- seq(zlim[1], zlim[2], length.out = PLEN)
                contours <- pretty(zlim)
              }
              else {
                breaks <- seq(zlim[1], zlim[2], length.out = 1 + 
                                length(col))
                contours <- seq(zlim[1], zlim[2], length.out = 1 + 
                                  length(col))
              }
            }
            breaksOrig <- breaks
            breaks[1] <- zrange[1]
            breaks[length(breaks)] <- zrange[2]
          }
          if (missing(col)) 
            col <- oce.colorsPalette(n = length(breaks) - 
                                       1)
          if (is.function(col)) 
            col <- col(n = length(breaks) - 1)
        }
      }
      oceDebug(debug, "plot:", TRUE, "; fullpage:", fullpage, "\n")
      if (plot) {
        if (fullpage)
        {#added by emb 
          #hidden by emb par(mai = ifelse(pc$mai1f > 0, pc$mai1f, 0))
          par(mai = mai)#added by emb
        }#added by emb
        else par(mai = ifelse(pc$mai1 > 0, pc$mai1, 0))
        oceDebug(debug, "A. par(mai=c(", paste(round(par("mai"), 
                                                     1), collapse = ","), "))\n")
        oceDebug(debug, "A. par(mar=c(", paste(round(par("mar"), 
                                                     1), collapse = ","), "))\n")
        if (!breaksGiven) {
          palette <- seq(zlim[1], zlim[2], length.out = PLEN)
          if (pos == 1 || pos == 3) {
            image(x = palette, y = 1, z = matrix(palette, 
                                                 ncol = 1), axes = FALSE, xlab = "", ylab = "", 
                  col = col, zlim = zlim)
          }
          else if (pos == 2 || pos == 4) {
            FIN <- par("fin")
            PIN <- par("pin")
            MAI <- par("mai")
            oceDebug(debug, "mai[2] and mail[4] add to", 
                     MAI[2] + MAI[4], "fin[1]=", FIN[1], "so image will occupy ", 
                     FIN[1] - MAI[2] - MAI[4], "inches\n")
            oceDebug(debug, "mai[2] and mail[4] add to", 
                     MAI[2] + MAI[4], "pin[1]=", PIN[1], "so image will occupy ", 
                     FIN[1] - MAI[2] - MAI[4], "inches\n")
            image(x = 1, y = palette, z = matrix(palette, 
                                                 nrow = 1), axes = FALSE, xlab = "", ylab = "", 
                  col = col, zlim = zlim)
          }
          else {
            stop("pos must be 1, 2, 3 or 4")
          }
        }
        else {
          palette <- seq(zlim[1], zlim[2], length.out = PLEN)
          oceDebug(debug, "drawing palette image, with par('mai')=c(", 
                   paste(round(par("mai"), 2), collapse = ","), 
                   ")\n")
          oceDebug(debug, "palette image width =", par("fin")[1] - 
                     par("mai")[2] - par("mai")[4], "in\n")
          oceDebug(debug, "palette image height =", par("fin")[2] - 
                     par("mai")[1] - par("mai")[3], "in\n")
          oceDebug(debug, "par('pin')=c(", paste(format(par("pin"), 
                                                        2), collapse = ","), ") in\n")
          oceDebug(debug, "par('fin')=c(", paste(format(par("fin"), 
                                                        2), collapse = ","), ") in\n")
          if (pos == 1 || pos == 3) {
            image(x = palette, y = 1, z = matrix(palette, 
                                                 ncol = 1), axes = FALSE, xlab = "", ylab = "", 
                  breaks = breaksOrig, col = col, zlim = zlim)
          }
          else if (pos == 2 || pos == 4) {
            oceDebug(debug, "B. par(mai=c(", paste(round(par("mai"), 
                                                         1), collapse = ","), "))\n")
            oceDebug(debug, "B. x non-margin width: ", par("fin")[1] - 
                       par("mai")[2] - par("mai")[4], "\n")
            oceDebug(debug, "B. y non-margin height: ", par("fin")[2] - 
                       par("mai")[1] - par("mai")[3], "\n")
            oceDebug(debug, "B. par(mar=c(", paste(round(par("mar"), 
                                                         1), collapse = ","), "))\n")
            image(x = 1, y = palette, z = matrix(palette, 
                                                 nrow = 1), axes = FALSE, xlab = "", ylab = "", 
                  breaks = breaksOrig, col = col, zlim = zlim)
          }
          else {
            stop("pos must be 1, 2, 3 or 4")
          }
        }
        if (drawContours) {
          if (pos == 1 || pos == 3) {
            if (levelsGiven) 
              abline(v = levels)
            else abline(v = contours)
          }
          else if (pos == 2 || pos == 4) {
            if (levelsGiven) 
              abline(h = levels)
            else abline(h = contours)
          }
          else {
            stop("pos must be 1, 2, 3 or 4")
          }
        }
        box()
        drawTriangles <- rep(drawTriangles, length.out = 2)
        if(is.na(drawTrianglesLOW) | is.na(drawTrianglesUP))
        {
          drawTriangles <- rep(drawTriangles, length.out = 2)
        }
        else
        {
          drawTriangles <- c(drawTrianglesLOW,drawTrianglesUP)
        }
        
        if (any(drawTriangles, na.rm = TRUE)) {
          mai <- par("mai")
          fin <- par("fin")
          width <- fin[1] - mai[2] - mai[4]
          paletteHeight <- fin[2] - mai[1] - mai[3]
          usr <- par("usr")
          dx <- usr[2] - usr[1]
          dy <- usr[4] - usr[3]
          if (pos == 2 || pos == 4) triangleHeight <- 1/3 * width * dy/dx/paletteHeight
          if (pos == 1 || pos == 3) triangleHeight <- 1/3 * paletteHeight * dx/dy/width#prova
          oceDebug(debug, "triangleHeight=", triangleHeight, 
                   "(user units)\n")
          if (drawTriangles[2]) {
            if (pos == 1 || pos == 3) {
              polygon(c(usr[2] + c(0, triangleHeight, 0)),
                      c(usr[3],  0.5 * (usr[3] + usr[4]), usr[4]), 
                      col = darken(col[length(col)],factor=factorDarkenTriangles), border = darken(col[length(col)],factor=factorDarkenTriangles), xpd = TRUE)
              lines(c(usr[2] + c(0, triangleHeight, 0)),
                    c(usr[3],  0.5 * (usr[3] + usr[4]), usr[4]), xpd = TRUE)
            }
            else if (pos == 2 || pos == 4) {
              polygon(c(usr[1], 0.5 * (usr[1] + usr[2]), 
                        usr[2]), usr[4] + c(0, triangleHeight, 0), 
                      col = darken(col[length(col)],factor=factorDarkenTriangles), border = darken(col[length(col)],factor=factorDarkenTriangles), xpd = TRUE)
              lines(c(usr[1], 0.5 * (usr[1] + usr[2]), usr[2]), 
                    usr[4] + c(0, triangleHeight, 0), xpd = TRUE)
            }
          }
          if (drawTriangles[1]) {
            if (pos == 1 || pos == 3) {
              polygon(c(usr[1] + c(0, -triangleHeight, 0)),
                      c(usr[3],  0.5 * (usr[3] + usr[4]), usr[4]), 
                      col = darken(col[1],factor=factorDarkenTriangles), border =  darken(col[1],factor=factorDarkenTriangles), xpd = TRUE)
              lines(c(usr[1] + c(0, -triangleHeight, 0)),
                    c(usr[3],  0.5 * (usr[3] + usr[4]), usr[4]), xpd = TRUE)
            }
            else if (pos == 2 || pos == 4) {
              polygon(c(usr[1], 0.5 * (usr[1] + usr[2]), 
                        usr[2]), usr[3] + c(0, -triangleHeight, 0), 
                      col = darken(col[1],factor=factorDarkenTriangles), border =  darken(col[1],factor=factorDarkenTriangles), xpd = TRUE)
              lines(c(usr[1], 0.5 * (usr[1] + usr[2]), usr[2]), 
                    usr[3] + c(0, -triangleHeight, 0), xpd = TRUE)
            }
          }
        }
        if (zIsTime && is.null(at)) {
          at <- as.numeric(pretty(zlim))
        }
        else if (is.null(at)) {
          if (missing(axisPalette)) {
            at <- if (!is.null(contours) & is.null(at)) 
              prettyLocal(contours, 10)
            else prettyLocal(palette, 10)
          }
          else {
            at <- if (!is.null(contours) & is.null(at)) 
              prettyLocal(contours, 6)
            else prettyLocal(palette, 6)
          }
        }
        if (is.null(labels)) {
          if (zIsTime) {
            if (!missing(tformat)) {
              labels <- format(numberAsPOSIXct(at), format = tformat)
            }
            else {
              labels <- abbreviateTimeLabels(numberAsPOSIXct(at), 
                                             ...)
            }
          }
          else {
            labels <- format(at)
          }
        }
        labels <- sub("^[ ]*", "", labels)
        labels <- sub("[ ]*$", "", labels)
        if (!missing(axisPalette)) 
          axis <- axisPalette
        if (pos == 1) {
          axis(side = 1, at = at, labels = labels, mgp = c(2.5, 
                                                           0.7, 0), cex.axis = cex.axis,tck=lengthTCKlegend)
          if(haveZlab) 
          {
            if(!is.na(legend.lineDrawPalette)) line=legend.lineDrawPalette
            if(is.na(legend.lineDrawPalette)) line = getOption("oceMgp")[1]
            if(!is.na(cex.legendPalette))
            {
              mtext(zlab, side = 1, line = line,#getOption("oceMgp")[1], 
                    cex = cex.legendPalette, cex.axis = cex.axis)
            }
            else
            {
              mtext(zlab, side = 1, line = line,#getOption("oceMgp")[1], 
                    cex = par("cex"), cex.axis = cex.axis)
            }
          }
        }
        else if (pos == 2) {
          axis(side = 2, at = at, labels = labels, mgp = c(2.5, 
                                                           0.7, 0), cex.axis = cex.axis,tck=lengthTCKlegend)
          if (haveZlab){ 
            mtext(zlab, side = 2, line = getOption("oceMgp")[1], 
                  cex = par("cex"), cex.axis = cex.axis)
          }
          
          if(doublePalette==T)
          {
            sequenceKM=c(100,400,700,1000,1300,1600,1900,2200)
            doublePaletteNumber=format(sequenceKM^2*pi, scientific = T)
            n1=substr(doublePaletteNumber, 1, 3)
            n2=substr(doublePaletteNumber, 9, 12)
            for(i in 1:length(doublePaletteNumber)) doublePaletteNumber[i]=paste(n1[i],n2[i],sep="")
            
            {
              axis(side = 4, 
                   at = sqrt(as.numeric(doublePaletteNumber)/pi),#at, 
                   labels = doublePaletteNumber,#pi*as.numeric(labels)^2, 
                   mgp = c(2.5, 
                           0.7, 0), cex.axis = cex.axis,tck=lengthTCKlegend)
              if (haveZlab) 
                mtext(expression(paste("km"^"2")),#zlab, 
                      side = 4, line = getOption("oceMgp")[1], 
                      cex = par("cex"), cex.axis = cex.axis)
            }
          }
        }
        else if (pos == 3) {
          axis(side = 3, at = at, labels = labels, mgp = c(2.5, 
                                                           0.7, 0), cex.axis = cex.axis,tck=lengthTCKlegend)
          if (haveZlab) 
            mtext(zlab, side = 3, line = getOption("oceMgp")[1], 
                  cex = par("cex"), cex.axis = cex.axis)
        }
        else if (pos == 4) {
          axis(side = 4, at = at, labels = labels, mgp = c(2.5, 
                                                           0.7, 0), cex.axis = cex.axis,tck=lengthTCKlegend)
          if (haveZlab){ 
            mtext(zlab, side = 4, line = getOption("oceMgp")[1], 
                  cex = par("cex"), cex.axis = cex.axis)
          }
          
          
          if(doublePalette==T)
          {
            sequenceKM=c(100,400,700,1000,1300,1600,1900,2200)
            doublePaletteNumber=round(sequenceKM^2*pi/100000,1)
            doublePaletteNumber=c(0.3,   5.0,  15,  31,  53, 80, 110, 150)
            
            {
              axis(side = 2, 
                   at = sqrt(as.numeric(doublePaletteNumber*100000)/pi),#at, 
                   labels = doublePaletteNumber,#pi*as.numeric(labels)^2, 
                   mgp = c(2.5, 
                           0.7, 0), cex.axis = cex.axis,tck=lengthTCKlegend)
              if (haveZlab) 
                mtext(expression(paste("10"^"5"," km"^"2")),#zlab, 
                      side = 2, line = getOption("oceMgp")[1]*0.78, 
                      cex = par("cex"), cex.axis = cex.axis)
            }
          }
        }
        else {
          stop("pos must be 1, 2, 3 or 4")
        }
      }
      if (fullpage) {
        #hidden by emb 
        par(mai = pc$mai0)
        #par(mai = mai)#added by emb
      }
      else {
        if (zlimGiven) {
          par(new = TRUE, mai = pc$mai2)
        }
        else {
          par(mai = pc$mai2)
        }
      }
      oceDebug(debug, "at end of drawPalette(), par('mai') yields c(", 
               paste(format(par("mai"), digits = 2), collapse = ","), 
               ")\n")
      oceDebug(debug, "} # drawPalette()\n", unindent = 1)
      invisible()
    }
  }
}
#### END








##################################################################################################################################
#### START Images/Plots
{
  
  
  # Required steps for regridding the final spatial plots
  {
    ## SmoothRegrid = TRUE or FALSE indicates whether the regridding of the spatial field is done for the final plot (it does not affect any statistical computation)
    ## xSuperRegrid is the longitude vector of the regridded field.
    ## ySuperRegrid is the latitude vector of the regridded field.
    
    #Resolution of the regridded field
    resRegridLong=0.5
    resRegridLat=0.5


    if(nameVariable=="mrso")
    {
      # For mrso we fix the target resolution to 0.5° x 0.5°, consistent with the crop-region mask file used below (mask05.mat).
      # (readMat("/home/bevacqua/globalStorylines/ddd_dataMasks/GauppCropRegions/mask05.RData"))
      resRegridLong=0.5
      resRegridLat=0.5

      # Chosing in which cases doing the regridding
      if(DeltaTwarming==2 & ssp=="ssp585")
      {
        SmoothRegrid=TRUE
      }
      else
      {
        SmoothRegrid=FALSE
      }

      if(SmoothRegrid==TRUE)
      {
        # Define target high-resolution lon/lat grid
        xSuperRegrid=seq(min(long),max(long),by=resRegridLong)
        ySuperRegrid=seq(min(lat),max(lat),by=resRegridLat)
        
        # Define matrix with points to be considered for regridding
        pointsRegriddedLandLogical=matrix(NA,length(xSuperRegrid),length(ySuperRegrid))
        
        ## Find which points of pointsRegriddedLandLogical fall over land
        {
          library(sf)
          library(spData)
          points <- expand.grid(xSuperRegrid, ySuperRegrid)
          pts <- st_as_sf(points, coords=1:2, crs=4326)
          
          ## Find which points fall over land
          ii <- !is.na(as.double(as.character(st_intersects(pts, world))))
          landLogical=matrix(ii,length(xSuperRegrid),length(ySuperRegrid))
          pointsRegriddedLandLogical[which(landLogical==1)]=0
          pointsRegriddedLandLogical[which(landLogical==0)]=1
          #image.plot(xSuperRegrid, ySuperRegrid,pointsRegriddedLandLogical)

          # Flip values to obtain required values for mask
          pointsRegriddedLandLogicalNEW=pointsRegriddedLandLogical
          pointsRegriddedLandLogicalNEW[which(pointsRegriddedLandLogical==1)]=0
          pointsRegriddedLandLogicalNEW[which(pointsRegriddedLandLogical==0)]=1
          pointsRegriddedLandLogical=pointsRegriddedLandLogicalNEW
          #image.plot(xSuperRegrid, ySuperRegrid,pointsRegriddedLandLogical)

        }

        # Read the binary matrix that provides grid points with crop regions
        {
          # Reading crop regions
          library(session)
          tryCatch({
            restore.session("/home/bevacqua/globalStorylines/ddd_dataMasks/GauppCropRegions/mask05.RData") # -> Here an extra file at higher resolution than the one used above for identificaiton of crop region is used (it is the same but higegher resolution), this is only used for final plots at higher resolution for asthetic purposes only (it does not affect any computation!)
                }, error=function(e){})
          gaupp_mat_data05=mask05
        }

        # Combine crop-region mask with land mask
        {
          # Indices of crop-region grid cells
          ilong_ilat_indexVector_Regridded=which(gaupp_mat_data05==1)

          # Remove points that are on the ocean
          iLand=which(pointsRegriddedLandLogical==1)
          ilong_ilat_indexVector_Regridded=intersect(ilong_ilat_indexVector_Regridded,iLand)
          
          # Save final crop-region indices (for plotting later)
          ilong_ilat_indexVector_cropRegions_Regridded=ilong_ilat_indexVector_Regridded
          
        }

      }
    }
    if(nameVariable=="tasmax")
    {
      # Chosing in which cases doing the regridding
      if(DeltaTwarming==2 & ssp=="ssp585")
      {
        SmoothRegrid=TRUE
      }
      else
      {
        SmoothRegrid=FALSE
      }

      if(SmoothRegrid==TRUE)
      {
        # Define target high-resolution lon/lat grid
        xSuperRegrid=seq(min(long),max(long),by=resRegridLong)
        ySuperRegrid=seq(min(lat),max(lat),by=resRegridLat)
        
        # Define matrix with points to be considered for regridding
        pointsRegriddedLandLogical=matrix(NA,length(xSuperRegrid),length(ySuperRegrid))
        
        # Build land/ocean mask on the regridded grid (used later apart for plot)
        {
          library(sf)
          library(spData)
          points <- expand.grid(xSuperRegrid, ySuperRegrid)
          pts <- st_as_sf(points, coords=1:2, crs=4326)
          
          ## Find which points fall over land
          ii <- !is.na(as.double(as.character(st_intersects(pts, world))))
          landLogical=matrix(ii,length(xSuperRegrid),length(ySuperRegrid))
          pointsRegriddedLandLogical[which(landLogical==1)]=0
          pointsRegriddedLandLogical[which(landLogical==0)]=1

          # Manual corrections: remove residual misclassified points in some regions (empirically tuned)
          #
          # Remove residual points in Canada
          ix=which(xSuperRegrid > -120 & xSuperRegrid < -100)
          iy=which(ySuperRegrid > 47 & ySuperRegrid < 52)
          pointsRegriddedLandLogical[ix,iy]=0#2
          #
          # Remove residual points in Egypt
          ix=which(xSuperRegrid > 26 & xSuperRegrid < 37)
          iy=which(ySuperRegrid > 21 & ySuperRegrid < 23)
          pointsRegriddedLandLogical[ix,iy]=0#2
          #
          ix=which(xSuperRegrid > 24 & xSuperRegrid < 27)
          iy=which(ySuperRegrid > 21 & ySuperRegrid < 30)
          pointsRegriddedLandLogical[ix,iy]=0#2

          # Flip values to obtain required values for mask
          pointsRegriddedLandLogicalNEW=pointsRegriddedLandLogical
          pointsRegriddedLandLogicalNEW[which(pointsRegriddedLandLogical==1)]=0
          pointsRegriddedLandLogicalNEW[which(pointsRegriddedLandLogical==0)]=1
          pointsRegriddedLandLogical=pointsRegriddedLandLogicalNEW
        }

        
        # Build region index at high resolution [identify indicies of locations in low income countries)]
        {
          longHighRes_Regridded=xSuperRegrid
          latHighRes_Regridded=ySuperRegrid
          
          ilong_ilat_indexVector_Regridded=list()
          for(iCountry in 1:length(region))
          {
            print(paste(100*iCountry/length(region),"% or regions processed"))
            ilong_ilat_indexVector_Regridded[[iCountry]]=list()
            #
            for(iSubRegion in 1:length(region[[iCountry]]))
            {
              coord=expand.grid(x = longHighRes_Regridded, y = latHighRes_Regridded)
              coord=data.frame(long=coord$x,lat=coord$y)
              library(sp)
              inside=point.in.polygon(point.x=coord$long, point.y=coord$lat, pol.x=region[[iCountry]][[iSubRegion]]$long, pol.y=region[[iCountry]][[iSubRegion]]$lat)
              #
              ilong_ilat_indexVector_Regridded[[iCountry]][[iSubRegion]]=which(inside!=0)
            }
          }
          ilong_ilat_indexVector_Regridded=unlist(ilong_ilat_indexVector_Regridded) 
        }
        iSelectedRegion_Regridded=ilong_ilat_indexVector_Regridded


      }
    }
    if(nameVariable=="tos")
    {
      # Chosing in which cases doing the regridding
      if(DeltaTwarming==2 & ssp=="ssp585")
      {
        SmoothRegrid=TRUE
      }
      else
      {
        SmoothRegrid=FALSE
      }

      if(SmoothRegrid==TRUE)
      {
        # Define target high-resolution lon/lat grid
        xSuperRegrid=seq(min(long),max(long),by=resRegridLong)
        ySuperRegrid=seq(min(lat),max(lat),by=resRegridLat)
        
        # Define matrix with points to be considered for regridding
        pointsRegriddedLandLogical=matrix(NA,length(xSuperRegrid),length(ySuperRegrid))
        
        # Build land/ocean mask on the regridded grid
        {
          library(sf)
          library(spData)
          points <- expand.grid(xSuperRegrid, ySuperRegrid)
          pts <- st_as_sf(points, coords=1:2, crs=4326)
          
          ## Find which points fall over land
          ii <- !is.na(as.double(as.character(st_intersects(pts, world))))#ii <- !is.na(as.numeric(st_intersects(pts, world)))
          landLogical=matrix(ii,length(xSuperRegrid),length(ySuperRegrid))
          pointsRegriddedLandLogical[which(landLogical==1)]=0
          pointsRegriddedLandLogical[which(landLogical==0)]=1

          # Manual corrections: remove residual misclassified points in some regions (empirically tuned)
          #
          # Remove residual points in Canada
          ix=which(xSuperRegrid > -120 & xSuperRegrid < -100)
          iy=which(ySuperRegrid > 47 & ySuperRegrid < 52)
          pointsRegriddedLandLogical[ix,iy]=0
          #
          # Remove residual points in Egypt
          ix=which(xSuperRegrid > 26 & xSuperRegrid < 37)
          iy=which(ySuperRegrid > 21 & ySuperRegrid < 23)
          pointsRegriddedLandLogical[ix,iy]=0
          #
          ix=which(xSuperRegrid > 24 & xSuperRegrid < 27)
          iy=which(ySuperRegrid > 21 & ySuperRegrid < 30)
          pointsRegriddedLandLogical[ix,iy]=0
        }

        # Recompute ilong_ilat_indexVector_Good_Regridded (indicies of relevant points), which is needed for graphical purposes only – it is part of the READ FISHERIES at the beginning
        # This is very slow, so the result is saved the first time and reloaded afterwards.        
        file=paste("/home/bevacqua/globalStorylines/ddd_dataMasks/EEZ_land_union_v3_202003_fisheries", #directorySaveOut,
                      "/001_infoForRegriddedMapsSST",
                      "_resRegridLong",resRegridLong,
                      "_resRegridLat",resRegridLat,
                      "_v2.Rdata",sep="")      
        fileExist<- file.exists(file)
        if(!fileExist & allModelsHaveSameLongLat)
        {    
          
          # Identify indicies of locations that are part of the fisheries regions
          {
            coord=expand.grid(x = xSuperRegrid, y = ySuperRegrid)
            coord=data.frame(long=coord$x,lat=coord$y)
            ilong_ilat_indexVector_Regridded=list()
            library(sp)
            for(iRegion in 1:length(region))#1:length(regionCoord))
            {
              print(paste(round(100*iRegion/length(region),1),"% of regions"))

              #library(sp)
              inside=point.in.polygon(point.x=coord$long, point.y=coord$lat, pol.x=region[[iRegion]]$long, pol.y=region[[iRegion]]$lat)
              
              ilong_ilat_indexVector_Regridded[[iRegion]]=which(inside!=0)
            }
            # Unique set of fisheries grid cells
            ilong_ilat_indexVector_Regridded=unique(unlist(ilong_ilat_indexVector_Regridded))
          }
          
          # It follows the same part of code that was used about to define the fisheries when reading the climate models. 
          #
          #ilong_ilat_landNAlocations=which(!is.na(dataU[,,1])) # not needed
          #ilong_ilat_indexVector_Good=intersect(ilong_ilat_indexVector,ilong_ilat_landNAlocations) # not needed
          ilong_ilat_indexVector_Good_Regridded=ilong_ilat_indexVector_Regridded
          


          # Removing locations aroun N and S Poles as mentioned in the Methods. This is done in a way to obtain similar removed areas to Cheung et al. (https://www.science.org/doi/full/10.1126/sciadv.abh0895).
          ilong_ilat_land_nonPolarLocations_Regridded=which(coord$lat <= 71 & coord$lat >= -60)
          
          # Add locations over Europe
          iADD=which(coord$lat <= 75 & coord$lat >= -60 & coord$long > -80 & coord$long < 55)
          ilong_ilat_land_nonPolarLocations_Regridded=unique(c(ilong_ilat_land_nonPolarLocations_Regridded,iADD))

          # Add locations over Canada
          iADD=which(coord$lat <= 73 & coord$lat >= -60 & coord$long > -180 & coord$long < -100)
          ilong_ilat_land_nonPolarLocations_Regridded=unique(c(ilong_ilat_land_nonPolarLocations_Regridded,iADD))
          
          # Restrict to non-polar locations
          ilong_ilat_indexVector_Good_Regridded=intersect(ilong_ilat_indexVector_Good_Regridded,ilong_ilat_land_nonPolarLocations_Regridded)
          
          # Only select ocean points
          ilong_ilat_indexVector_Good_Regridded=intersect(ilong_ilat_indexVector_Good_Regridded,which(pointsRegriddedLandLogical==1))


          # Save indices for later use (avoid recomputing this slow step)
          save(ilong_ilat_indexVector_Good_Regridded,
                file=file)
        }
        else
        {
          # If file already exists, simply load precomputed indices
          tryCatch({
            restore.session(file)
          }, error=function(e){})
          ilong_ilat_indexVector_Good_Regridded
        }
      }
    }
    
  
  }





  # Defining required parameters and directories for plotting and saving figures for each fo the considered sectors. 
  {
    if(nameVariable=="fwi") 
    {
      colorsDIV <- rev(colorRampPalette(rev(brewer.pal(11,'BrBG')))(18))
      colorsDIV <- colorsDIV[c(1:8,11:18)]
      colors <- rev(colorRampPalette(rev(brewer.pal(9,'BuGn')))(15))
      colorsText <- rev(colorRampPalette(rev(brewer.pal(9,'YlOrBr')))(10))

      # Parameters for plotting absolute values
      ZLIM_1a=c(-1,10)
      col_1a=c("#d1e5f0",colorsText)
      numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
      
      # Parameters for plotting deviation from mutimodel mean
      ZLIM_deviation=c(-8,8)
      colorsDIV3 <- colorRampPalette(rev(brewer.pal(11,'RdBu')))(17)
      col=colorsDIV3
      col_deviation=col[-c(9)]
      numbersPalette_deviation=seq(-8,8,by=2) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_deviation=seq(-8,8,by=2) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
    
      legend.lab_1a=expression(paste(Delta,"FWIx"))
      legend.lab_DeltaDelta =expression(paste(Delta,"[",Delta,"FWIx","]"))
      legend.lab_DeltaMetric=expression(paste(Delta,"FWIx over forests")) 

      dir.create(file.path(paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,sep="")), showWarnings = TRUE, recursive = TRUE)  
      directoryIMG=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,"/IMG",
                      "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                        "_PlusXdegExp",DeltaTwarming,
                        "_annualMax",
                        "_v2",
                      sep="")
      #
      # If the directory already exists, it will not do anything (so nothing will be deleted) and just send a warning! ;)
      dir.create(file.path(directoryIMG), showWarnings = TRUE)  
    }
    if(nameVariable=="pr") 
    {
      colorsDIV <- rev(colorRampPalette(rev(brewer.pal(11,'BrBG')))(14))
      colorsDIV <- colorsDIV[c(1:6,9:14)]
      colors <- rev(colorRampPalette(rev(brewer.pal(9,'BuGn')))(15))
      colorsText <- rev(colorRampPalette(rev(brewer.pal(9,'YlOrBr')))(15))

      # Parameters for plotting absolute values
      ZLIM_1a=c(-60,60)
      col_1a=(colorsDIV)
      numbersPalette_1a=seq(-60,60,by=20) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_1a=seq(-60,60,by=20) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
      
      # Parameters for plotting deviation from mutimodel mean
      ZLIM_deviation=c(-30,30)
      col_deviation=colorsDIV
      numbersPalette_deviation=seq(-30,30,by=10) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_deviation=seq(-30,30,by=10) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
    
      
      legend.lab_1a=expression(paste(Delta,"Rx5day"," (%)"))
      legend.lab_DeltaMetric=expression(paste(Delta,"Rx5day over highly populated areas (%)"))
      legend.lab_DeltaDelta = expression(paste(Delta,"[",Delta,"Rx5day"," (%)]"))  

      dir.create(file.path(paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,sep="")), showWarnings = TRUE, recursive = TRUE)   
      directoryIMG=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,"/IMG",
                        "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                          "_PlusXdegExp",DeltaTwarming,
                          "_annualMax",
                          "_v2",
                        sep="")
      #
      # If the directory already exists, it will not do anything (so nothing will be deleted) and just send a warning! ;)
      dir.create(file.path(directoryIMG), showWarnings = TRUE)
    }
    if(nameVariable=="mrso") 
    {
      colorsDIV <- rev(colorRampPalette(rev(brewer.pal(11,'BrBG')))(16))
      colorsText <- rev(colorRampPalette(rev(brewer.pal(9,'YlOrBr')))(15))
      
      # Parameters for plotting absolute values
      #ZLIM_1a=c(-40,40)
      col_1a=rev(colorsDIV)
      #numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      #at_numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
      #
      # -> no values below 20 given the threhsold used for soil moisture drought:
      ZLIM_1a=c(-20,40)
      col_1a=col_1a[5:length(col_1a)]
      numbersPalette_1a=seq(-20,40,by=10) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_1a=seq(-20,40,by=10) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
      
      # Parameters for plotting deviation from mutimodel mean
      colorsDIVhere <- rev(colorRampPalette(rev(brewer.pal(11,'BrBG')))(20))
      ZLIM_deviation=c(-50,50)
      col_deviation=rev(colorsDIVhere)
      numbersPalette_deviation=seq(-45,45,by=15) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_deviation=seq(-45,45,by=15) #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
    
      legend.lab_1a = expression(paste(Delta," Drought frequency (%)"))
      legend.lab_DeltaDelta =expression(paste(Delta,"[",Delta," Drought frequency (%)","]"))
      legend.lab_DeltaMetric=expression(paste(Delta," Drought frequency over breadbaskets (%)")) 
       
      dir.create(file.path(paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,sep="")), showWarnings = TRUE, recursive = TRUE)  
      directoryIMG=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,"/IMG",
                      "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                        "_PlusXdegExp",DeltaTwarming,
                        "_TextMarg",TextremeMarginal,"yrs",
                        "_v2",
                      sep="")
      #
      # If the directory already exists, it will not do anything (so nothing will be deleted) and just send a warning! ;)
      dir.create(file.path(directoryIMG), showWarnings = TRUE)
    } 
    if(nameVariable=="tasmax") 
    {
      colorsDIV <- rev(colorRampPalette(rev(brewer.pal(11,'BrBG')))(18))
      colorsDIV <- colorsDIV[c(1:8,11:18)]
      colors <- rev(colorRampPalette(rev(brewer.pal(9,'BuGn')))(15))
      colorsText <- rev(colorRampPalette(rev(brewer.pal(9,'YlOrBr')))(14))

      # Parameters for plotting absolute values
      ZLIM_1a=c(0,3.5)
      col_1a=colorsText
      numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
      
      # Parameters for plotting deviation from mutimodel mean
      ZLIM_deviation=c(-2,2)
      colorsDIV3 <- colorRampPalette(rev(brewer.pal(11,'RdBu')))(17)
      col=colorsDIV3
      col=col[-c(9)]
      col_deviation=col
      numbersPalette_deviation=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_deviation=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
    
      if(nameVariable=="tasmax")
      {
        legend.lab_1a = expression(paste(Delta,"TXx"," (°C"^"",")"))
        legend.lab_DeltaDelta =expression(paste(Delta,"[",Delta,"TXx"," (°C"^"",")]"))
        legend.lab_DeltaMetric=expression(paste(Delta,"TXx over low-income countries"," (°C"^"",")"))
      }

      dir.create(file.path(paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,sep="")), showWarnings = TRUE, recursive = TRUE)   
      directoryIMG=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,"/IMG",
                        "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                          "_PlusXdegExp",DeltaTwarming,
                          "_annualMax",
                          "_v2",
                        sep="")
      #
      # If the directory already exists, it will not do anything (so nothing will be deleted) and just send a warning! ;)
      dir.create(file.path(directoryIMG), showWarnings = TRUE)  
    }
    if(nameVariable=="tos")
    {
      colorsDIV <- rev(colorRampPalette(rev(brewer.pal(11,'BrBG')))(15))
      colorsDIV2 <- colorRampPalette(rev(brewer.pal(11,'PiYG')))(15)
      colors <- rev(colorRampPalette(rev(brewer.pal(9,'BuGn')))(15))
      colorsText <- rev(colorRampPalette(rev(brewer.pal(9,'YlOrBr')))(20)) #(15))

      # Parameters for plotting absolute values
      ZLIM_1a=c(0,2)
      col_1a=colorsText
      numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_1a=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
      
      # Parameters for plotting deviation from mutimodel mean
      colorsDIV3 <- colorRampPalette(rev(brewer.pal(11,'RdBu')))(21)
      col=colorsDIV3
      col=col[-c(11)]
      col_deviation=col
      ZLIM_deviation=c(-0.5,0.5)
      numbersPalette_deviation=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of labels for ticks on palette axis (must correspond with at)
      at_numbersPalette_deviation=NULL #if NULL, ok as it is, no need to only select some numbers to avoid blank asymmetric spaces -- optional vector of positions for the labels
     
      legend.lab_1a=expression(paste(Delta,"SSText"," (°C"^"",")"))
      legend.lab_DeltaDelta=expression(paste(Delta,"[",Delta,"SSText"," (°C"^"",")]"))
      legend.lab_DeltaMetric=expression(paste(Delta,"SSText over fisheries"," (°C"^"",")"))

      dir.create(file.path(paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,sep="")), showWarnings = TRUE, recursive = TRUE)       
      directoryIMG=paste("/home/bevacqua/globalStorylines/bbb_unifiedFinalCodeForMultipleSectors/",nameExperiment,"/IMG_",nameExperiment,"/IMG",
                      "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                        "_PlusXdegExp",DeltaTwarming,
                        "_TextMarg",TextremeMarginal,"yrs",
                        "_v2",
                      sep="")
      # If the directory already exists, it will not do anything (so nothing will be deleted) and just send a warning! ;)
      dir.create(file.path(directoryIMG), showWarnings = TRUE)
    }
  }
  
  


  # Graphical parameters for plots
  {
    # not really needed
    YLIMplot=c(-61,88)
    XLIMplot=c(-180,180)
    
    resolutionMap=0

    cexStippling=0.05
    colStippling="black"
    
    formatImage="png"
    RESpng=600
    
    widthPerPanel=2102.1
    heightPerPanel=1624.35
    fractionPalette=0.2
    
    maiMainPanelAlone=c(0.05,0,0.2,0)
    cex.main=1.3
    mainTitle.line=-0.8
    
    maiPalette=c(0.43,0.4,0,0.4)
    cex.axis=1.2
    cex.legendPalette=0.85
    lengthTCKlegend=-0.15
    legend.lineDrawPalette=2.0
  }
  
  
  
  
  
  
  
  

  # An extra function for plots
  plotPanel=function(longHERE,latHERE,z,ZLIM,col,main,legend.lab,plotPalette=TRUE,
                     varAddAgreement=NULL,NmodelsVarAddAgreement=6,
                     varModelDisagreementAccountingForNatVar=NULL,NmodelsDisagreeingAccountingForNatVar=NULL,
                     projectionType="+proj=moll",
                     cex.main=NULL,
                     returnValuesForWritingSourceFile = FALSE)  # if TRUE, propagate map grid + values from image.plot.OCE() to the caller
  {
    # Note that if returnValuesForWritingSourceFile=FALSE, this simply only does the plot without returning ValuesForWritingSourceFile
    ValuesForWritingSourceFile=image.plot.OCE(longHERE,latHERE,z,zlim=ZLIM,
                                              main=main,
                                              mainTitle.line=mainTitle.line,
                                              xlab="",ylab="",xaxt="n",yaxt="n",ylim=YLIMplot,col=col,
                                              #
                                              plotPalette=FALSE,posPalette=NA,doNotLeaveSpacePalette=TRUE,
                                              maiMainPanelAlone=maiMainPanelAlone,
                                              cex.main=cex.main,
                                              projectionType=projectionType,
                                              returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
    
    # NEVER USED IN THIS PAPER (irrelevant here)
    {
      if(!is.null(varAddAgreement))
      {
        mapPoints(expand.grid(x = longHERE, y = latHERE)[which(varAddAgreement>=NmodelsVarAddAgreement),][,1],
                  expand.grid(x = longHERE, y = latHERE)[which(varAddAgreement>=NmodelsVarAddAgreement),][,2],
                  pch=19,cex=cexStippling,col=colStippling)
      }
      if(!is.null(varModelDisagreementAccountingForNatVar) & !is.null(NmodelsDisagreeingAccountingForNatVar))
      {
        aaa=ModelDisagreementViaNatVar(variable=varModelDisagreementAccountingForNatVar,NmodelsDisagreeingAccountingForNatVar=NmodelsDisagreeingAccountingForNatVar)
        
        mapPoints(expand.grid(x = longHERE, y = latHERE)[which(aaa==1),][,1],
                  expand.grid(x = longHERE, y = latHERE)[which(aaa==1),][,2],
                  pch=19,cex=cexStippling,col="magenta")
      }
    }
    
    #par(mar=c(0,0,0,0))    
    if(plotPalette)
    {
      # Note that if returnValuesForWritingSourceFile this simply only does the plot and returnValuesForWritingSourceFile is not defined
      ValuesForWritingSourceFile=image.plot.OCE(longHERE,latHERE,z,zlim=ZLIM,
                                                col=col,plotOnlyPalette=TRUE,
                                                fullpagePalette=TRUE,
                                                posPalette=1,
                                                legend.lab = legend.lab,
                                                maiPalette=maiPalette,
                                                cex.axis=cex.axis,
                                                cex.legendPalette=cex.legendPalette,
                                                lengthTCKlegend=lengthTCKlegend,
                                                legend.lineDrawPalette=legend.lineDrawPalette,
                                                cex.main=cex.main,
                                                returnValuesForWritingSourceFile=FALSE)  # this never returns data for source file
    }
    
    if(returnValuesForWritingSourceFile) return(ValuesForWritingSourceFile) # when requested, return grid + field instead of just plotting (required for saving source files of some Figures)

  }




  # Function to add letters to top-left of each panel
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




 






  # Relavant for figure 1 (main figure of each sector) only: For figures that go to main text (three main sectors), it creates both PDF and JPEG; otherwise: only JPEG.
  is_mainFigures_case <- (nameVariable %in% c("pr", "fwi", "mrso") & DeltaTwarming==2  & ssp=="ssp585")
  formatList <- if (is_mainFigures_case) c("pdf", "jpeg") else "jpeg"
  #
  for(format in formatList){

    if(format=="pdf"){
        # WITH this (keeps identical proportions by converting px → inches using RESpng):
        cairo_pdf(file=paste(directoryIMG,"/Figure1_MainFigureSector_",nameExperiment,"_",ssp,".pdf",sep=""),
              width = (2*widthPerPanel) / RESpng,
              height = (2*heightPerPanel + heightPerPanel*(1 - fractionPalette)) / RESpng,
              onefile = FALSE)
    }
    if(format=="jpeg"){
        jpeg(file=paste(directoryIMG,"/Figure1_MainFigureSector_",nameExperiment,"_",ssp,".jpeg",sep=""),
            width=2*widthPerPanel,
            height=2*heightPerPanel+heightPerPanel*(1-fractionPalette),
            units="px",res=RESpng,
            quality = 100) 
    }

    # Figure plot
    {  
      par(family = "Helvetica")   # add this to follow Nature guidelines on font
      
      quartetto=c(1, 6,
                  2, 6,
                  3, 6,
                  4, 7,
                  5, 7)
      nf <- layout(matrix(c(quartetto), 
                          nrow=5, byrow=TRUE),
                  heights=c(
                    heightPerPanel*(1-fractionPalette),
                    heightPerPanel*fractionPalette,
                    heightPerPanel*(1-fractionPalette),
                    heightPerPanel*(1-fractionPalette),
                    heightPerPanel*fractionPalette))
      
      #temporary 
      landLogicalNotExtended=landLogicalExtended


      # Saving source files, this will be saved only for the main figures (the main figures in the main text of the three main sectors)
      returnValuesForWritingSourceFile=is_mainFigures_case
      if (returnValuesForWritingSourceFile)
      {
        library(openxlsx)
        
        wbSource <- NULL
        wbSource <- createWorkbook()
      
        ## ---- helpers for saving source data file ----
        library(openxlsx)
        save_map_source_to_wb <- function(wb, longitude, latitude, matrixZ, sheet = "data") {

          if (!is.matrix(matrixZ)) {
            matrixZ <- as.matrix(matrixZ)
          }

          if (length(longitude) != nrow(matrixZ) || length(latitude) != ncol(matrixZ)) {
            stop("Dimension mismatch: length(longitude) must equal nrow(matrixZ) and ",
                "length(latitude) must equal ncol(matrixZ).")
          }

          df <- data.frame(longitude = longitude, matrixZ)
          colnames(df)[-1] <- paste0("lat_", latitude)

          addWorksheet(wb, sheet)
          writeData(wb, sheet, df)
        }
      }

      


      # PANEL A
      #
      ZLIM=ZLIM_1a
      col=col_1a
      {
        z=MMmeanDelta[[nameVariableToPlot]]
        main=expression(paste("Multimodel mean"))
        #
        if(nameVariable=="pr" | nameVariable=="fwi")
        {
          SmoothRegrid=TRUE
          ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          SmoothRegrid=FALSE
        }
        if(nameVariable=="mrso")
        {
          SmoothRegrid=SmoothRegrid
          if(SmoothRegrid==TRUE) plotOnlyCropRegions=FALSE
          ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
        }
        if(nameVariable=="tasmax")
        {
          SmoothRegrid=SmoothRegrid
          if(SmoothRegrid==TRUE) plotOnlyPoorCountries=FALSE
          ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
        }
        if(nameVariable=="tos")
        {
          SmoothRegrid=SmoothRegrid
          if(SmoothRegrid==TRUE) plotOnlyFisheries=FALSE
          ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
        }
        add_panel_letter("a", side = 3, adj = 0, line = -1.25, font = 2)
        #
        # ---- Save source data file: panel a ----
        if (returnValuesForWritingSourceFile) {
          save_map_source_to_wb(
            wb        = wbSource,
            longitude = ValuesForWritingSourceFile$longitude,
            latitude  = ValuesForWritingSourceFile$latitude,
            matrixZ   = ValuesForWritingSourceFile$matrixZ,
            sheet     = "panelA"
          )

        }
        
        

        
        # Plot legend only
        legend.lab=legend.lab_1a
        image.plot.OCE(long,lat,z,zlim=ZLIM,
                      col=col,
                      plotOnlyPalette=TRUE,
                      fullpagePalette=TRUE,
                      posPalette=1,
                      legend.lab = legend.lab,
                      maiPalette=maiPalette,
                      cex.axis=cex.axis,
                      cex.legendPalette=cex.legendPalette,
                      lengthTCKlegend=lengthTCKlegend,
                      legend.lineDrawPalette=legend.lineDrawPalette,
                      numbersPalette=numbersPalette_1a, 
                      at_numbersPalette=at_numbersPalette_1a)
      }


      
      
      # From now on set this to true as next maps are shown only across the spatial mask of each sector (this is meaningful/needed only when plotting regridded fields)
      if(nameVariable=="mrso")
      {  
        if(SmoothRegrid==TRUE) plotOnlyCropRegions=TRUE
      }
      if(nameVariable=="tasmax")
      {
        if(SmoothRegrid==TRUE) plotOnlyPoorCountries=TRUE
      }
      if(nameVariable=="tos")
      {
        if(SmoothRegrid==TRUE) plotOnlyFisheries=TRUE
      }





      # PANEL C
      #
      ZLIM=ZLIM_deviation
      col=col_deviation
      {
        {
          z=mapHigh-MMmeanDelta[[nameVariableToPlot]]
          main=expression(paste("    High impact-driver models, relative to multimodel mean  "))
          if(nameVariable=="pr" | nameVariable=="fwi")
          {
            zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
            ValuesForWritingSourceFile=plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
          if(nameVariable=="mrso")
          {
            if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
            ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
          if(nameVariable=="tasmax")
          {
            if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
            ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
          if(nameVariable=="tos")
          {
            if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
            ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
        }
        add_panel_letter("c", side = 3, adj = 0, line = -1.25, font = 2)
        #
        # ---- Save source data file: panel c ----
        if (returnValuesForWritingSourceFile) {
          save_map_source_to_wb(
            wb        = wbSource,
            longitude = ValuesForWritingSourceFile$longitude,
            latitude  = ValuesForWritingSourceFile$latitude,
            matrixZ   = ValuesForWritingSourceFile$matrixZ,
            sheet     = "panelC"
          )

 
        }
        # --------------------------------
      }
      





      # PANEL D
      #
      {
        {
          z=mapLow-MMmeanDelta[[nameVariableToPlot]]
          main=expression(paste("     Low impact-driver models, relative to multimodel mean   "))
          if(nameVariable=="pr" | nameVariable=="fwi")
          {
            zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
            ValuesForWritingSourceFile=plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
          if(nameVariable=="mrso")
          {
            if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
            ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
          if(nameVariable=="tasmax")
          {
            if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
            ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
          if(nameVariable=="tos")
          {
            if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
            ValuesForWritingSourceFile=plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE,returnValuesForWritingSourceFile=returnValuesForWritingSourceFile)
          }
        }
        add_panel_letter("d", side = 3, adj = 0, line = -1.25, font = 2)
        #
        # ---- Save source data file: panel d ----
        if (returnValuesForWritingSourceFile) {
          save_map_source_to_wb(
            wb        = wbSource,
            longitude = ValuesForWritingSourceFile$longitude,
            latitude  = ValuesForWritingSourceFile$latitude,
            matrixZ   = ValuesForWritingSourceFile$matrixZ,
            sheet     = "panelD"
          )

        }
        # --------------------------------
      }

            
            
      
      # Plot legend only
      legend.lab=legend.lab_DeltaDelta 
      image.plot.OCE(long,lat,z,zlim=ZLIM,
                    col=col,
                    plotOnlyPalette=TRUE,
                    fullpagePalette=TRUE,
                    posPalette=1,
                    legend.lab = legend.lab,
                    maiPalette=maiPalette,
                    cex.axis=cex.axis,
                    cex.legendPalette=cex.legendPalette,
                    lengthTCKlegend=lengthTCKlegend,
                    legend.lineDrawPalette=legend.lineDrawPalette,
                    numbersPalette=numbersPalette_deviation, #optional vector of labels for ticks on palette axis (must correspond with at)
                    at_numbersPalette=at_numbersPalette_deviation) #optional vector of positions for the labels
      
      





      # PANEL E
      {
        cexWarming_1b=0.8
        #
        printModelNames=FALSE
        cexModelNames_1b=0.6 # relevant if printModelNames=TRUE
        cexHighLowIndicatorLabel=0.85  # relevant if printModelNames=FALSE
        
        YLAB=legend.lab_DeltaMetric 
        {
          MARminiPlot=c(2.2,0,3.3,13) 
          par(mar=MARminiPlot) 
          
          x=rep(1,length(ListModels[iSingleEnsembleMember]))
          y=unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]
          extra=0.08*(max(y)-min(y)) 


          
          # Extract the considered SMILEs for this main plot (CanESM5 and MIROC6)
          SMILElist=unique(unlist(ListModels[duplicated(ListModels)]))
          #
          # Get indices of SMILEs that are not to be considered in this plot
          if(length(SMILElist) > 0)
          {
            notMainSMILEs = setdiff(SMILElist, mainSMILEs)
            iSMILE_not_considered <- which(unlist(ListModels) %in% notMainSMILEs)
            #ListModels[iSMILE_not_considered]
            if(length(iSMILE_not_considered) > 0) {
              yincludingSMILEs=unlist(MEANdelta[[nameMetric]][-c(iSMILE_not_considered)])
            } else {
              yincludingSMILEs=unlist(MEANdelta[[nameMetric]])
            }
          } else {
            yincludingSMILEs=unlist(MEANdelta[[nameMetric]])
          }
          #
          #
          #
          if(nameVariable=="pr") YLIM=c(min(c(min(yincludingSMILEs)-1.3*extra)),max(yincludingSMILEs)+1.0*extra)
          if(nameVariable=="fwi") YLIM=c(min(c(min(yincludingSMILEs)-1.1*extra)),max(yincludingSMILEs)+1.0*extra)
          if(nameVariable=="tos") YLIM=c(min(c(min(yincludingSMILEs)-0.9*extra)),max(yincludingSMILEs)+1.0*extra)
          if(nameVariable=="tasmax") YLIM=c(min(c(min(yincludingSMILEs)-1.35*extra)),max(yincludingSMILEs)+2.9*extra)
          if(nameVariable=="mrso") YLIM=c(min(c(0,min(yincludingSMILEs)-1.2*extra)),max(yincludingSMILEs)+0.7*extra)
          plot(x,y,ylim=YLIM,xlim=c(0.75+0.03+0.06,1.35+0.03),
              xlab="",
              ylab="",
              xaxt="n",
              yaxt="n",
              main="",type="n",bty="n",yaxs="i") 
          title(expression(paste("               Global climatic impact-driver")),line=1)
          add_panel_letter("  b", side = 3, adj = 0, line = 0.55, font = 2)
          axis(4, at = c(min(pretty(y))-100,pretty(y),max(pretty(y))+100));mtext(YLAB, side = 4, line = 3,cex=0.8)
          #
          # NEW
          widthLine=0.07
          val=2.2
          colMDbase="#d95f02"
          colWLbase="black"
          rect(xleft=1-widthLine/val, ybottom=-10000, xright=1+widthLine/val, ytop=10000, col = t_col(colMDbase, perc = 75), border = NA)#add grey background   
          shiftBetweenVerticalLines=3.75*widthLine
          rect(xleft=1+shiftBetweenVerticalLines-widthLine/val, ybottom=-10000, xright=1+shiftBetweenVerticalLines+widthLine/val, ytop=10000, col = t_col(colWLbase, perc = 85), border = NA)#add grey background     
          #
          #
          multipleLines=function(x,y,lwd,col){for(i in 1:length(x)) lines(c(x[i]-widthLine/2, x[i]+widthLine/2), c(y[i], y[i]), lwd = lwd, col=col)}
          #
          colSingleModels="grey40"
          colSMILEs="grey60"
          multipleLines(x,y,lwd=1,col=colSingleModels)
          #
          colStoryHigh=col[length(col)-2]
          colStoryLow=col[1+2]
          #
          printOnlyStorylineModelNames=TRUE # The name of the models are then plotted in Extended Data Figure + Tables as there is no space here
          if(printOnlyStorylineModelNames==FALSE)
          {
            text(x-widthLine/2.3,y,unlist(ListModels)[iSingleEnsembleMember],cex=0.5,pos=2)
          }
          if(printOnlyStorylineModelNames==TRUE)
          {
            y <- unlist(MEANdelta[[nameMetric]][iStoryHigh])
            x <- x[1:length(iStoryHigh)]
            labels <- unlist(ListModels)[iStoryHigh]
            orderY=order(y)
            y=y[orderY]
            x=x[orderY]
            labels=labels[orderY]

            # Function to adjust overlapping y-values
            adjust_y <- function(y) {
              if(length(y)>1)
              {
                adjusted_y <- y
                for(i in 2:length(y))
                {
                  rangeTooNear=(YLIM[2]-YLIM[1])/65
                  # The second is because if the shift I apply is too large then the next does not shift and the order in the lables appear to be chnged, so it is a secutiry check.
                  if(abs(adjusted_y[i] - adjusted_y[i-1]) < rangeTooNear | adjusted_y[i] < adjusted_y[i-1]) adjusted_y[i] <- adjusted_y[i-1] + rangeTooNear*1.2  # Adjust the shift value as needed
                }
                adjusted_y
              }
              else
              {
                adjusted_y=y
              }
            }
            # Adjust the y-values to avoid overlap
            y_opt <- adjust_y(y)
            # Plot the text with adjusted y-values
            if(printModelNames==TRUE) text(x-widthLine/2.3, y_opt, labels, cex = cexModelNames_1b, pos = 2)
            if(printModelNames==FALSE)
            {
              label_text <- "High impact-driver\nmodels"
              text(x - 1.35*widthLine, (max(y)+min(y))/2, labels = label_text, 
                  cex = cexHighLowIndicatorLabel, col = colStoryHigh, srt = 90, adj = c(0.5, 0.5))
            }
            




            y <- unlist(MEANdelta[[nameMetric]][iStoryLow])
            x <- x[1:length(iStoryLow)]
            labels <- unlist(ListModels)[iStoryLow]
            orderY=order(y)
            y=y[orderY]
            x=x[orderY]
            labels=labels[orderY]

            # Adjust the y-values to avoid overlap
            y_opt <- adjust_y(y)
            # Plot the text with adjusted y-values
            if(printModelNames==TRUE) text(x-widthLine/2.3, y_opt, labels, cex = cexModelNames_1b, pos = 2)
            if(printModelNames==FALSE)
            {
              label_text <- "Low impact-driver\nmodels"
              text(x - 1.35*widthLine, (max(y)+min(y))/2, labels = label_text, 
                  cex = cexHighLowIndicatorLabel, col = colStoryLow, srt = 90, adj = c(0.5, 0.5))
            }

          }
          #
          #
          # This below allow for plotting all cases separately so that visually in case of almost overallping lines, they look separated
          for(i_iStoryLow in 1:length(iStoryLow)) {x=1; y=unlist(MEANdelta[[nameMetric]][iStoryLow[i_iStoryLow]]); multipleLines(x,y,lwd = 3, col=1); multipleLines(x,y,lwd = 2, col=colStoryLow)}
          #
          # This below allow for plotting all cases separately so that visually in case of almost overallping lines, they look separated
          for(i_iStoryHigh in 1:length(iStoryHigh)) {x=1; y=unlist(MEANdelta[[nameMetric]][iStoryHigh[i_iStoryHigh]]); multipleLines(x,y,lwd = 3, col=1); multipleLines(x,y,lwd = 2, col=colStoryHigh)}
          #
          #
          # Multimodelmean 
          x=1; y=mean(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]); multipleLines(x,y, lwd = 3, col=1)
          label_text <- "Multimodel\nmean"
          text(x - 1.35*widthLine, y, labels = label_text, 
                cex = cexHighLowIndicatorLabel, col = 1, srt = 90, adj = c(0.5, 0.5))
          mtext(paste("Single models\nat ",DeltaTwarming,"°C",sep=""), side = 1, line = -0.35, at = 1, cex = 0.6, adj = 0.5, las = 1,padj = 1)
          
          if(DeltaTwarming==2 & ssp=="ssp585")
          {
            xcenter=1+shiftBetweenVerticalLines 
            mtext(paste(" Multimodel mean\n at multiple\n warming levels",sep=""), side = 1, line = -0.35, at = xcenter, cex = 0.6, adj = 0.5, las = 1,padj = 1)
          
            ySaved=list()
            for(DeltaTwarmingAdditional in List_DeltaTwarming_Auxiliary)
            {
              tryCatch({
                restore.session(file=paste(directorySaveOut,
                                          "/001_output_", DeltaTwarmingAdditional, "K_info",
                                          "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                                          "_PlusXdegExp",DeltaTwarmingAdditional,
                                          subsetFileName,
                                          "_ssp",ssp,
                                          "_v2.Rdata",sep=""))
              }, error=function(e){})
              tryCatch({
                MEANdelta_extra=NA
                iSingleEnsembleMember_extra=NA
                MEANdelta_extra=get(paste0("MEANdelta_", DeltaTwarmingAdditional, "K"))
                iSingleEnsembleMember_extra=get(paste0("iSingleEnsembleMember_", DeltaTwarmingAdditional, "K"))
                x=xcenter; y=mean(unlist(MEANdelta_extra[[nameMetric]])[iSingleEnsembleMember_extra]); multipleLines(x,y,lwd = 3, col=1)
                #
                if(nameVariable!="mrso") text(x+widthLine/2.3,y,paste("",DeltaTwarmingAdditional,"°C",sep=""),cex=cexWarming_1b,pos=4)
                if(nameVariable=="mrso") # just not overlap the WL text in this specific case
                {
                  if(DeltaTwarmingAdditional==3) text(x+widthLine/2.3,y+0.1,paste("",DeltaTwarmingAdditional,"°C",sep=""),cex=cexWarming_1b,pos=4)
                  if(DeltaTwarmingAdditional==2.5) text(x+widthLine/2.3,y-0.23,paste("",DeltaTwarmingAdditional,"°C",sep=""),cex=cexWarming_1b,pos=4)
                  if(DeltaTwarmingAdditional==4) text(x+widthLine/2.3,y,paste("",DeltaTwarmingAdditional,"°C",sep=""),cex=cexWarming_1b,pos=4)
                }
                print(y)
                ySaved[paste(DeltaTwarmingAdditional)]=y
              }, error=function(e){})
            }
            #Replot 2 degree
            x=xcenter; y=mean(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]);multipleLines(x,y,lwd = 3, col=1)#points(x,y,pch=19,col=1,cex=2)
            if(nameVariable!="mrso") text(x+widthLine/2.3,y,paste("",DeltaTwarming,"°C",sep=""),cex=cexWarming_1b,pos=4) 
            if(nameVariable=="mrso") text(x+widthLine/2.3,y-0.2,paste("",DeltaTwarming,"°C",sep=""),cex=cexWarming_1b,pos=4) # just not overlap the WL text in this specific case
            ySaved[paste(DeltaTwarming)]=y

            # Add arrow if some values are outside of plotted range [ATTENTION: built to work only if values are above (not below for whcih it works wrongly), which is fine for these studies here]
            if(nameVariable!="tasmax")
            {
              yUpperLim=max(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]) #it should be a bt more than this, but this is a good start to be safe
              iExtra=which(unlist(ySaved) > yUpperLim)
              if(length(iExtra) > 0)
              {
                icount=0
                for(DeltaTwarmingAdditional in List_DeltaTwarming_Auxiliary)
                  {
                    if(ySaved[paste(DeltaTwarmingAdditional)] > yUpperLim)
                    {
                      if(icount==0){
                        labelExtra=paste("",DeltaTwarmingAdditional,"°C",sep="")
                      }
                      if(icount>0){
                        labelExtra=paste("",DeltaTwarmingAdditional,"°C\n",labelExtra,sep="")
                      }
                      icount=icount+1
                    }
                  }
                  if(icount>0){labelExtra=paste("\n",labelExtra,sep="")}#to shift a bit 
                  Larrow=(YLIM[2]-YLIM[1])/20
                  ytext=max(yincludingSMILEs)+0.2*Larrow#[iSingleEnsembleMember])
                  text(x+widthLine/2.1,ytext,labelExtra,cex=cexWarming_1b,pos=4) 
                  arrows(x0=xcenter, y0=ytext-Larrow/2, x1 = xcenter, y1 =ytext+Larrow/2 , length = 0.05, angle = 30,code = 2, col = par("fg"), lty = par("lty"),lwd = par("lwd"))
              }
            }
            if(nameVariable=="tasmax") # For this case only not automatised
            {
              yUpperLim=max(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]) #it should be a bt more than this, but this is a good start to be safe
              labelExtra=paste("","4","°C",sep="")
              Larrow=(YLIM[2]-YLIM[1])/20
              ytext=3.92
              text(x+widthLine/2.1,ytext,labelExtra,cex=cexWarming_1b,pos=4) 
              arrows(x0=xcenter, y0=ytext-Larrow/2, x1 = xcenter, y1 =ytext+Larrow/2 , length = 0.05, angle = 30,code = 2, col = par("fg"), lty = par("lty"),lwd = par("lwd"))
            }
          }
          
          # Plot range derived from SMILE
          # Extract the considered SMILEs for this main plot (CanESM5 and MIROC6)
          SMILElist=unique(unlist(ListModels[duplicated(ListModels)]))
          if(length(SMILElist) > 0)
          {
            # keep only considered SMILEs
            SMILElist <- SMILElist[SMILElist %in% mainSMILEs]
            if(length(SMILElist) > 0)
            {
              xxx=1+0.65*widthLine 
              for(SMILE in SMILElist)
              {
                iSMILE=which(unlist(ListModels==SMILE))
                yyy=unlist(MEANdelta[[nameMetric]])[iSMILE]
                xxx=xxx+0.25*widthLine 
                
                # Width of the mini-rectangle (adjust as needed)
                w <- 0.14 * widthLine  # e.g. 5% of line width spacing

                # Low shading range
                rect(xxx - w/2, median(yyy), xxx + w/2, min(yyy),
                    col = t_col(colStoryLow, perc = 80), border = NA)

                # High shading range
                rect(xxx - w/2, median(yyy), xxx + w/2, max(yyy),
                    col = t_col(colStoryHigh, perc = 80), border = NA)

                # Middle quantile range (IQR or custom quantiles)
                rect(xxx - w/2, quantile(yyy, thValLow, type = 8),
                    xxx + w/2, quantile(yyy, thValHigh, type = 8),
                    col = colSMILEs, border = NA)


                print(SMILE)
              }
            }
          }
          
 


          # ---- Save source data file: panel b ----
          if (returnValuesForWritingSourceFile) {

            ### 1) Single-model values
            {
              allValues <- unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]

              df_single <- data.frame(
                Value  = allValues,
                IsHigh = iSingleEnsembleMember %in% iStoryHigh,
                IsLow  = iSingleEnsembleMember %in% iStoryLow
              )

              addWorksheet(wbSource, "panelB_single_models")
              writeData(wbSource, "panelB_single_models", df_single)
            }

            ### 2) Warming-level MMM values (only when panel B contains WLs)
            {
              if (DeltaTwarming == 2 & ssp == "ssp585") {

                df_wl <- data.frame(
                  WarmingLevel = names(ySaved),
                  MMM_value    = as.numeric(unlist(ySaved))
                )

                addWorksheet(wbSource, "panelB_warming_levels")
                writeData(wbSource, "panelB_warming_levels", df_wl)
              }
            }

            ### 3) SMILE ranges
            {
              if (length(SMILElist) > 0) {

                df_smile <- do.call(rbind, lapply(SMILElist, function(SMILE) {
                  iSMILE <- which(unlist(ListModels) == SMILE)
                  vals   <- unlist(MEANdelta[[nameMetric]])[iSMILE]

                  data.frame(
                    SMILE = SMILE,
                    min   = min(vals, na.rm = TRUE),
                    q_low = as.numeric(quantile(vals, thValLow,  type = 8, na.rm = TRUE)),
                    q_high= as.numeric(quantile(vals, thValHigh, type = 8, na.rm = TRUE)),
                    max   = max(vals, na.rm = TRUE)
                  )
                }))

                addWorksheet(wbSource, "panelB_SMILE_ranges")
                writeData(wbSource, "panelB_SMILE_ranges", df_smile)
              }
            }
          }
          # --------------------------------


        } 
        
        
        
        if(DeltaTwarming==2 & ssp=="ssp585")
        {
          par(mar=c(3.6, 2, 3.35, 13)) 
          #Uncertainty at DeltaTwarming
          uncertainty=list()
          uncertaintyLabel=list()
          i=1
          uncertainty[[i]]=max(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember])-min(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember])
          uncertaintyLabel[[i]]=paste("",DeltaTwarming,"°C",sep="")
          for(DeltaTwarmingAdditional in List_DeltaTwarming_Auxiliary)
          {
            i=i+1
            uncertainty[[i]]=ySaved[[paste(DeltaTwarmingAdditional)]]-ySaved[[paste(DeltaTwarming)]]
            uncertaintyLabel[[i]]=paste("",DeltaTwarming,"°C\nvs\n",DeltaTwarmingAdditional,"°C",sep="")
          }
          uncertainty=unlist(uncertainty) 
          uncertaintyLabel=unlist(uncertaintyLabel)
          custom_barplot <- function(values, names = NULL, width = 0.2, col = NULL, xlab = "", ylab = "", main = "", ylim= c(0, max(values))) {
            # Calculate the number of bars
            n_bars <- length(values)
            
            # Generate x-axis positions for the bars
            x_positions <- seq(1, n_bars)
            
            # Create the plot canvas without box and y-axis line
            plot(0, xlim = c(0.5, n_bars + 0.5), ylim = ylim, type = "n", xlab = xlab, ylab = "", main = main, xaxt = "n", yaxt="n", bty = "n")
            axis(4,at = unique(c(0,pretty(c(0,uncertainty)),Inf)));mtext(ylab, side = 4, line = 3,cex=0.8)
            
            
            # If colors are not provided, use default colors
            if (is.null(col)) {
              col <- rep(1, n_bars)
            }
            
            # Draw the bars
            for (i in 1:n_bars) {
              rect(x_positions[i] - width/2, 0, x_positions[i] + width/2, values[i], col = col[i])#,border=NA)
            }
            
            # Add names to the bars
            if (!is.null(names)) {
              mtext(names, side = 1, line = -0.55, at = x_positions, cex = 0.7, adj = 0.5, las = 1,padj = 1)
            }
          }
          YLIM=c(0,1.22*max(uncertainty))
          colMD=t_col(colMDbase, perc = 8)
          colWL=t_col(colWLbase, perc = 8)
          custom_barplot(uncertainty, names = uncertaintyLabel, width = 0.75, xlab = "", ylab = YLAB, ylim=YLIM, main = "",col=c(colMD,colWL,colWL,colWL))
          add_panel_letter("e", side = 3, adj = 0, line = 0.55, font = 2)

          legend("topright",
                c("Model differences",
                  "Multimodel mean differences"), 
                col=c(colMD,colWL), 
                pch=c(15,15),
                pt.cex=c(1.65,1.65),
                cex=0.9,
                bty = "n")   

          # Save numbers for paper in text file
          {
            # Define the file path
            file_path <- paste0(directoryIMG, "/numbersPaper_", nameExperiment, "_", ssp, ".txt")
            # Remove the file if it already exists
            if (file.exists(file_path)) {
              file.remove(file_path)
            }


            # Extract the uncertainties
            uncertainty_at2 <- uncertainty[[1]]
            differenceMMM_4minus2 <- uncertainty[[which(List_DeltaTwarming_Auxiliary == 4)+1]]
            uncertainty_ratio <-  uncertainty_at2 / differenceMMM_4minus2

            # Write to the file
            writeLines(
              c(
                paste("uncertainty_at2:", uncertainty_at2),
                paste("differenceMMM_4minus2:", differenceMMM_4minus2),
                paste("uncertainty_at2 / differenceMMM_4minus2:", uncertainty_ratio)
              ),
              file_path
            )
          }




          # ---- Save source data file: panel e ----
          if (returnValuesForWritingSourceFile) {

            df_e <- data.frame(
              Category = uncertaintyLabel,
              Value    = uncertainty
            )

            addWorksheet(wbSource, "panelE")
            writeData(wbSource, "panelE", df_e)
          }





        }
      }





      if (returnValuesForWritingSourceFile) { #Finally: save the single Excel file for Source data, at the very end.
        fileAll <- file.path(
          directoryIMG,
          paste0("SourceFile_Figure1_", nameExperiment, "_", ssp, ".xlsx")
        )
        saveWorkbook(wbSource, fileAll, overwrite = TRUE)
      }



    }
    dev.off()
  }











  # Figure ExtendedDataFigure2 (for each sector this is plotted separately)
  #
  if(DeltaTwarming==2  & ssp=="ssp585") #not needed in the other cases [it works otherwise]
  {
    jpeg(file=paste(directoryIMG,"/ExtendedDataFigure2_FigureSMILEs_",nameExperiment,"_",ssp,".jpeg",sep=""),
        width=widthPerPanel,
        height=heightPerPanel*fractionPalette+2*heightPerPanel*(1-fractionPalette),
        units="px",res=RESpng,
        quality = 100) 
    {  
      par(family = "Helvetica")   # add this to follow Nature guidelines on font

      quartetto=c(1,
                  1,
                  1)
      nf <- layout(matrix(c(quartetto), 
                          nrow=3, byrow=TRUE),
                  heights=c(
                    heightPerPanel*(1-fractionPalette),
                    heightPerPanel*fractionPalette,
                    heightPerPanel*(1-fractionPalette)))
      



      cexWarming_1b=0.8
      #
      printModelNames=TRUE #FALSE
      cexModelNames_1b=0.6 # relevant if printModelNames=TRUE
      cexHighLowIndicatorLabel=0.85  # relevant if printModelNames=FALSE
      
      YLAB=legend.lab_DeltaMetric 
      {
        MARminiPlot=c(2.2,0,3.3,9)
        par(mar=MARminiPlot) 
        
        x=rep(1,length(ListModels[iSingleEnsembleMember]))
        y=unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]
        extra=0.08*(max(y)-min(y))  


        
        # All data and SMILEs used here (no need to select specific SMILEs)
        yincludingSMILEs=unlist(MEANdelta[[nameMetric]])
        #
        if(nameVariable=="pr") YLIM=c(min(c(min(yincludingSMILEs)-1.3*extra)),max(yincludingSMILEs)+1.0*extra)
        if(nameVariable=="fwi") YLIM=c(min(c(min(yincludingSMILEs)-1.1*extra)),max(yincludingSMILEs)+1.0*extra)
        if(nameVariable=="tos") YLIM=c(min(c(min(yincludingSMILEs)-0.9*extra)),max(yincludingSMILEs)+1.0*extra)
        if(nameVariable=="tasmax") YLIM=c(min(c(min(yincludingSMILEs)-1.35*extra)),max(yincludingSMILEs)+2.9*extra)
        if(nameVariable=="mrso") YLIM=c(min(c(0,min(yincludingSMILEs)-1.2*extra)),max(yincludingSMILEs)+0.7*extra)
        
        deltaNEW=0.1
        plot(x,y,ylim=YLIM,xlim=c(0.75+0.03+0.06-deltaNEW,1.35+0.03-deltaNEW),
            xlab="",
            ylab="",
            xaxt="n",
            yaxt="n",
            main="",type="n",bty="n",yaxs="i") 
        
        if(nameVariable=="pr") add_panel_letter("      a", side = 3, adj = 0, line = 0.55, font = 2)
        if(nameVariable=="mrso") add_panel_letter("      b", side = 3, adj = 0, line = 0.55, font = 2)
        if(nameVariable=="fwi") add_panel_letter("      c", side = 3, adj = 0, line = 0.55, font = 2)
        if(nameVariable=="tasmax") add_panel_letter("      d", side = 3, adj = 0, line = 0.55, font = 2)
        if(nameVariable=="tos") add_panel_letter("      e", side = 3, adj = 0, line = 0.55, font = 2)


        
    
        

        axis(4, at = c(min(pretty(y))-100,pretty(y),max(pretty(y))+100));mtext(YLAB, side = 4, line = 3,cex=0.8)
        #
        widthLine=0.055
        val=2.2
        colMDbase="#d95f02"
        colWLbase="black"
        rect(xleft=1-widthLine/val, ybottom=-10000, xright=1+widthLine/val, ytop=10000, col = t_col(colMDbase, perc = 75), border = NA)
        shiftBetweenVerticalLines=3.75*widthLine
        rect(xleft=1+shiftBetweenVerticalLines-widthLine/val -5.3*widthLine/val, 
             ybottom=-10000, 
             xright=1+shiftBetweenVerticalLines+widthLine/val +2.2*widthLine/val, 
             ytop=10000, col = t_col(colWLbase, perc = 95), border = NA)
        #
        #
        multipleLines=function(x,y,lwd,col){for(i in 1:length(x)) lines(c(x[i]-widthLine/2, x[i]+widthLine/2), c(y[i], y[i]), lwd = lwd, col=col)}
        #
        colSingleModels="grey40"
        colSMILEs="grey60"
        multipleLines(x,y,lwd=1,col=colSingleModels)
        #
        colStoryHigh=col[length(col)-2]
        colStoryLow=col[1+2]
        #
        printOnlyStorylineModelNames=TRUE
        if(printOnlyStorylineModelNames==FALSE)
        {
          text(x-widthLine/2.3,y,unlist(ListModels)[iSingleEnsembleMember],cex=0.5,pos=2)
        }
        if(printOnlyStorylineModelNames==TRUE)
        {
          y <- unlist(MEANdelta[[nameMetric]][iStoryHigh])
          x <- x[1:length(iStoryHigh)]
          labels <- unlist(ListModels)[iStoryHigh]
          orderY=order(y)
          y=y[orderY]
          x=x[orderY]
          labels=labels[orderY]

          # Function to adjust overlapping y-values
          adjust_y <- function(y) {
            if(length(y)>1)
            {
              adjusted_y <- y
              for(i in 2:length(y))
              {
                rangeTooNear=(YLIM[2]-YLIM[1])/65
                # The second is because if the shift I apply is too large then the next does not shift and the order in the lables appear to be chnged, so it is a secutiry check.
                if(abs(adjusted_y[i] - adjusted_y[i-1]) < rangeTooNear | adjusted_y[i] < adjusted_y[i-1]) adjusted_y[i] <- adjusted_y[i-1] + rangeTooNear*1.2  # Adjust the shift value as needed
              }
              adjusted_y
            }
            else
            {
              adjusted_y=y
            }
          }
          # Adjust the y-values to avoid overlap
          y_opt <- adjust_y(y)
          # Plot the text with adjusted y-values
          if(printModelNames==TRUE) text(x-widthLine/2.3, y_opt, labels, cex = cexModelNames_1b, pos = 2)
          if(printModelNames==FALSE)
          {
            label_text <- "High impact-driver\nmodels"
            text(x - 1.35*widthLine, (max(y)+min(y))/2, labels = label_text, 
                cex = cexHighLowIndicatorLabel, col = colStoryHigh, srt = 90, adj = c(0.5, 0.5))
          }
          




          y <- unlist(MEANdelta[[nameMetric]][iStoryLow])
          x <- x[1:length(iStoryLow)]
          labels <- unlist(ListModels)[iStoryLow]
          orderY=order(y)
          y=y[orderY]
          x=x[orderY]
          labels=labels[orderY]

          # Adjust the y-values to avoid overlap
          y_opt <- adjust_y(y)
          # Plot the text with adjusted y-values
          if(printModelNames==TRUE) text(x-widthLine/2.3, y_opt, labels, cex = cexModelNames_1b, pos = 2)
          if(printModelNames==FALSE)
          {
            label_text <- "Low impact-driver\nmodels"
            text(x - 1.35*widthLine, (max(y)+min(y))/2, labels = label_text, 
                cex = cexHighLowIndicatorLabel, col = colStoryLow, srt = 90, adj = c(0.5, 0.5))
          }

        }
        #
        #
        # This below allow for plotting all cases separately so that visually in case of almost overallping lines, they look separated
        for(i_iStoryLow in 1:length(iStoryLow)) {x=1; y=unlist(MEANdelta[[nameMetric]][iStoryLow[i_iStoryLow]]); multipleLines(x,y,lwd = 3, col=1); multipleLines(x,y,lwd = 2, col=colStoryLow)}
        #
        # This below allow for plotting all cases separately so that visually in case of almost overallping lines, they look separated
        for(i_iStoryHigh in 1:length(iStoryHigh)) {x=1; y=unlist(MEANdelta[[nameMetric]][iStoryHigh[i_iStoryHigh]]); multipleLines(x,y,lwd = 3, col=1); multipleLines(x,y,lwd = 2, col=colStoryHigh)}
        #
        #
        # Multimodelmean 
        x=1; y=mean(unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]); multipleLines(x,y, lwd = 3, col=1)
        label_text <- "Multimodel\nmean"
        text(x - 1.35*widthLine, y, labels = label_text, 
              cex = cexHighLowIndicatorLabel, col = 1, srt = 90, adj = c(0.5, 0.5))
        
        mtext(paste("Single models\n(one ens. member)",sep=""), side = 1, line = -0.35, at = 1, cex = 0.6, adj = 0.5, las = 1,padj = 1, col=t_col(colMDbase, perc = 25))
        xcenter=1+shiftBetweenVerticalLines 
        mtext(paste("SMILEs        ",sep=""), side = 1, line = -0.35, at = xcenter, cex = 0.6, adj = 0.5, las = 1,padj = 1, col=t_col(colWLbase, perc = 35))
      
        
    


        # Plot range derived from SMILE
        # All SMILEs used here (no need to select specific SMILEs)
        SMILElist=unique(unlist(ListModels[duplicated(ListModels)]))
        if(length(SMILElist) > 0)
        {
          # Reorder: first mainSMILEs (in their given order), then the rest [so that it aligns with plot Figure 1]
          SMILElist <- c(
            intersect(mainSMILEs, SMILElist),  # those that are both considered and present
            setdiff(SMILElist, mainSMILEs)     # all others [it works also if there are no other SMILEs]
          )

          xxx=1+0.65*widthLine 
          for(SMILE in SMILElist)
          {
            iSMILE=which(unlist(ListModels==SMILE))
            yyy=unlist(MEANdelta[[nameMetric]])[iSMILE]
            xxx=xxx+0.6*widthLine 
            
            # Width of the mini-rectangle (adjust as needed)
            w <- 0.2 * widthLine  # e.g. 5% of line width spacing

            # Low shading range
            rect(xxx - w/2, median(yyy), xxx + w/2, min(yyy),
                col = t_col(colStoryLow, perc = 80), border = NA)

            # High shading range
            rect(xxx - w/2, median(yyy), xxx + w/2, max(yyy),
                col = t_col(colStoryHigh, perc = 80), border = NA)

            # Middle quantile range (IQR or custom quantiles)
            rect(xxx - w/2, quantile(yyy, thValLow, type = 8),
                xxx + w/2, quantile(yyy, thValHigh, type = 8),
                col = colSMILEs, border = NA)
            #points(rep(xxx,length(yyy)),yyy,pch=19,cex=0.005) 
            
            #Double check values, all ok. 
            print(SMILE)
            print(sort(yyy))
            cat("Min:", min(yyy), "\n")
            cat("Max:", max(yyy), "\n")
            cat("Quantiles (0, 1):", quantile(yyy, c(0, 1), type = 8), "\n")
            cat("Quantiles (thValLow, thValHigh):", quantile(yyy, c(thValLow, thValHigh), type = 8), "\n")
            print("")
            
            nMembers <- length(iSMILE)  # number of ensemble members for this SMILE
            SMILE_nMembers_label <- paste0(SMILE, " (", nMembers, ")")
            
            if(YLIM[2]-max(yyy) > min(yyy)-YLIM[1]){
              text(xxx+w*0.4,max(yyy), SMILE_nMembers_label,cex=0.6,pos=3,srt = 90,offset=nchar(SMILE_nMembers_label)*0.155)
            } else {
              text(xxx-w*0.4,min(yyy), SMILE_nMembers_label,cex=0.6,pos=1,srt = 90,offset=nchar(SMILE_nMembers_label)*0.155)
            }
           
          }
        }
        

      }

      printModelNames=FALSE #re-set to false just in case to avoid issues
      
    }
    dev.off()
  }



 

  # Figure ExtendedDataFigure1-3-4, that is depending on the sector, this is ExtendedDataFigure 1, 3 or 4
  #
  if(DeltaTwarming==2)
  { 
    # Plot individual storylines (single models)
    if(ssp=="ssp585") #not needed in the other cases [it works otherwise]
    {
      if (nameVariable %in% c("pr", "fwi", "mrso")) # <- For paper, this image is only used for the three main sectors
      {
        ncol=length(iStoryHigh)
        jpeg(file=paste(directoryIMG,"/ExtendedDataFigure1-3-4_",nameExperiment,"_",ssp,".jpeg",sep=""),
            width=ncol*widthPerPanel,
            height=2*heightPerPanel+2*heightPerPanel*(1-fractionPalette),
            units="px",res=RESpng,
            quality = 100) 
        {
          par(family = "Helvetica")   # add this to follow Nature guidelines on font

          ns=(length(iStoryHigh)+length(iStoryLow))
          quartetto=c(1:ns,
                      rep(ns+1,ns/2))
          quartetto=c(quartetto,quartetto+ns+1)
          nf <- layout(matrix(c(quartetto), 
                              nrow=6, byrow=TRUE),
                      heights=c(
                        heightPerPanel*(1-fractionPalette),
                        heightPerPanel*(1-fractionPalette),
                        heightPerPanel*fractionPalette,
                        #
                        heightPerPanel*(1-fractionPalette),
                        heightPerPanel*(1-fractionPalette),
                        heightPerPanel*fractionPalette))
          
          #temporary 
          landLogicalNotExtended=landLogicalExtended
          if(nameVariable=="pr" | nameVariable=="fwi") SmoothRegrid=FALSE
          if(nameVariable=="mrso") SmoothRegrid=SmoothRegrid
          if(nameVariable=="tasmax") SmoothRegrid=SmoothRegrid
          if(nameVariable=="tos") SmoothRegrid=SmoothRegrid
          
          iLetter=1
          {
            ZLIM=ZLIM_deviation
            col=col_deviation 
            for(iModel in iStoryHigh[rev(order(unlist(MEANdelta[[nameMetric]])[iStoryHigh]))])
            {
              main <- bquote("    High impact-driver (" * .(paste(ListModels[iModel])) * "), relative to MMM")
              letterPanel=letters[iLetter]
              if(ListModels[iModel]=="HadGEM3-GC31-LL" | ListModels[iModel]=="HadGEM3-GC31-MM" | ListModels[iModel]=="EC-Earth3-Veg-LR")
              {
                main <- bquote("    High impact-driver (" * .(paste(ListModels[iModel])) * "), rel. to MMM") # Too long text
              }
              iLetter=iLetter+1
              z=MEANdelta[[nameVariableToPlot]][[iModel]]-MMmeanDelta[[nameVariableToPlot]]
              if(nameVariable=="pr" | nameVariable=="fwi")
              {
                zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              if(nameVariable=="mrso")
              {
                if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              if(nameVariable=="tasmax")
              {
                if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              if(nameVariable=="tos")
              {
                if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              add_panel_letter(paste(" ",letterPanel,sep=""), side = 3, adj = 0, line = -1.25, font = 2)
            }
            #
            #
            for(iModel in iStoryLow[order(unlist(MEANdelta[[nameMetric]])[iStoryLow])])
            {
              main <- bquote("    Low impact-driver (" * .(paste(ListModels[iModel])) * "), relative to MMM")
              letterPanel=letters[iLetter]
              iLetter=iLetter+1
              z=MEANdelta[[nameVariableToPlot]][[iModel]]-MMmeanDelta[[nameVariableToPlot]]
              if(nameVariable=="pr" | nameVariable=="fwi")
              {
                zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              if(nameVariable=="mrso")
              {
                if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              if(nameVariable=="tasmax")
              {
                if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              if(nameVariable=="tos")
              {
                if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
              }
              add_panel_letter(paste(" ",letterPanel,sep=""), side = 3, adj = 0, line = -1.25, font = 2)
            }
            
            
            # Plot legend only
            legend.lab=legend.lab_DeltaDelta
            image.plot.OCE(long,lat,z,zlim=ZLIM,
                          col=col,
                          plotOnlyPalette=TRUE,
                          fullpagePalette=TRUE,
                          posPalette=1,
                          legend.lab = legend.lab,
                          maiPalette=maiPalette,
                          cex.axis=cex.axis,
                          cex.legendPalette=cex.legendPalette,
                          lengthTCKlegend=lengthTCKlegend,
                          legend.lineDrawPalette=legend.lineDrawPalette)
          }


          {
            ZLIM=ZLIM_1a
            col=col_1a
            for(iModel in iStoryHigh[rev(order(unlist(MEANdelta[[nameMetric]])[iStoryHigh]))])
            {
              main <- bquote("    High impact-driver (" * .(paste(ListModels[iModel])) * ")")
              letterPanel=letters[iLetter]
              iLetter=iLetter+1
              z=MEANdelta[[nameVariableToPlot]][[iModel]]
              if(nameVariable=="pr")
              {
                zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "%              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="fwi")
              {
                zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="mrso")
              {
                if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "%              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="tasmax")
              {
                if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "°C              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="tos")
              {
                if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "°C              "), col="black", pos=2, offset=0,cex=1)
              }
              add_panel_letter(paste(" ",letterPanel,sep=""), side = 3, adj = 0, line = -1.25, font = 2)
            }
            for(iModel in iStoryLow[order(unlist(MEANdelta[[nameMetric]])[iStoryLow])])
            {
              main <- bquote("    Low impact-driver (" * .(paste(ListModels[iModel])) * ")")
              letterPanel=letters[iLetter]
              iLetter=iLetter+1
              z=MEANdelta[[nameVariableToPlot]][[iModel]]
              if(nameVariable=="pr")
              {
                zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "%              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="fwi")
              {
                zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="mrso")
              {
                if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "%              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="tasmax")
              {
                if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "°C              "), col="black", pos=2, offset=0,cex=1)
              }
              if(nameVariable=="tos")
              {
                if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
                plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                mapText(lon=-180, lat=-75, bquote(f[m] == .(round(MEANdelta[[nameMetric]][[iModel]],2)) * "°C              "), col="black", pos=2, offset=0,cex=1)
              }
              add_panel_letter(paste(" ",letterPanel,sep=""), side = 3, adj = 0, line = -1.25, font = 2)
            }
            
            # Plot legend only
            legend.lab=legend.lab_1a
            image.plot.OCE(long,lat,z,zlim=ZLIM,
                          col=col,
                          plotOnlyPalette=TRUE,
                          fullpagePalette=TRUE,
                          posPalette=1,
                          legend.lab = legend.lab,
                          maiPalette=maiPalette,
                          cex.axis=cex.axis,
                          cex.legendPalette=cex.legendPalette,
                          lengthTCKlegend=lengthTCKlegend,
                          legend.lineDrawPalette=legend.lineDrawPalette)
          }
        }
        dev.off() 
      }
    }

    


    # Figure ExtendedDataFigure5 and ExtendedDataFigure6 (for each sector this is plotted separately)
    #
    if(ssp=="ssp585")
    {

      # Computations for obtaining Figure ExtendedDataFigure6
      #
      # Show how the storylines differ from taking top and bottom outcomes at each gid point individually
      {
        matrixStat=array(NA,dim=c(length(long),
                              length(lat),
                              length(iSingleEnsembleMember)))
        for(iModel in 1:length(iSingleEnsembleMember)) matrixStat[,,iModel]=MEANdelta[[nameVariableToPlot]][[iSingleEnsembleMember[iModel]]]
        #
        calc_average_topBottom <- function(values,typeTopBottom=NA) {
          if(typeTopBottom=="top")
          {
            sortedValues <- sort(values, decreasing = TRUE)
            average <- mean(sortedValues[1:length(iStoryHigh)])
          }
          if(typeTopBottom=="bottom")
          {
            sortedValues <- sort(values, decreasing = FALSE)
            average <- mean(sortedValues[1:length(iStoryLow)])
          }
          return(average)
        }
        mapTopQuantile=apply(matrixStat, c(1, 2), calc_average_topBottom, typeTopBottom = "top")
        mapBottomQuantile=apply(matrixStat, c(1, 2), calc_average_topBottom, typeTopBottom = "bottom")
      }
      #
      # Figure ExtendedDataFigure6 (for each sector this is plotted separately)
      #
      if (nameVariable %in% c("pr", "fwi", "mrso")) # <- For paper, this image is only used for the three main sectors
      {
        ncol=3
        nrow=1
        jpeg(file=paste(directoryIMG,"/ExtendedDataFigure6_",nameExperiment,"_",ssp,".jpeg",sep=""),
            width=ncol*widthPerPanel,
            height=nrow*heightPerPanel,
            units="px",res=RESpng,
            quality = 100) 
        {  
          par(family = "Helvetica")   # add this to follow Nature guidelines on font

          {
            quartetto=c(1,2,4,
                        3,3,4)
            nf <- layout(matrix(c(quartetto), 
                                nrow=2, byrow=TRUE),
                        heights=c(
                          heightPerPanel*(1-fractionPalette),
                          heightPerPanel*fractionPalette))
          }
          
          #temporary 
          landLogicalNotExtended=landLogicalExtended
          if(nameVariable=="pr" | nameVariable=="fwi") SmoothRegrid=FALSE
          if(nameVariable=="mrso") SmoothRegrid=SmoothRegrid
          if(nameVariable=="tasmax") SmoothRegrid=SmoothRegrid
          if(nameVariable=="tos") SmoothRegrid=SmoothRegrid
          
          

          ZLIM=ZLIM_deviation
          col=col_deviation 
          # First panel
          {
            z=mapTopQuantile-MMmeanDelta[[nameVariableToPlot]]
            main=expression(paste(bold("(a)")," Spatially incoherent High impact-driver, relative to MMM"))
            if(nameVariable=="pr") main=expression(paste("  Spatially incoherent High impact-driver, relative to MMM ")) #Spaces added so as to ansure text is not attached in two panels
            if(nameVariable=="mrso") main=expression(paste("  Spatially incoherent High impact-driver, relative to MMM "))
            if(nameVariable=="fwi") main=expression(paste("  Spatially incoherent High impact-driver, relative to MMM "))
            if(nameVariable=="tasmax") main=expression(paste("  Spatially incoherent High impact-driver, relative to MMM "))
            if(nameVariable=="tos") main=expression(paste("  Spatially incoherent High impact-driver, relative to MMM "))
            #
            if(nameVariable=="pr" | nameVariable=="fwi") 
            {
              zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
              plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="mrso")
            {
              if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
              plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="tasmax")
            {
              if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
              plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="tos")
            {
              if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
              plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="pr") add_panel_letter("a", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="mrso") add_panel_letter("d", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="fwi") add_panel_letter("g", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="tasmax") add_panel_letter("j", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="tos") add_panel_letter("m", side = 3, adj = 0, line = -1.25, font = 2)
          }

          # Second panel
          {
            z=mapBottomQuantile-MMmeanDelta[[nameVariableToPlot]]
            main=expression(paste(bold("(b)")," Spatially incoherent Low impact-driver, relative to MMM"))
            if(nameVariable=="pr") main=expression(paste("        Spatially incoherent Low impact-driver, relative to MMM")) #Spaces added so as to ansure text is not attached in two panels
            if(nameVariable=="mrso") main=expression(paste("        Spatially incoherent Low impact-driver, relative to MMM"))
            if(nameVariable=="fwi") main=expression(paste("        Spatially incoherent Low impact-driver, relative to MMM"))
            if(nameVariable=="tasmax") main=expression(paste("        Spatially incoherent Low impact-driver, relative to MMM"))
            if(nameVariable=="tos") main=expression(paste("        Spatially incoherent Low impact-driver, relative to MMM"))
            #
            if(nameVariable=="pr" | nameVariable=="fwi")
            {
              zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
              plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="mrso")
            {
              if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
              plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="tasmax")
            {
              if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
              plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="tos")
            {
              if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
              plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
            }
            if(nameVariable=="pr") add_panel_letter("  b", side = 3, adj = 0, line = -1.25, font = 2) #Spaces added so as to ansure text is not attached in two panels
            if(nameVariable=="mrso") add_panel_letter("  e", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="fwi") add_panel_letter("  h", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="tasmax") add_panel_letter("  k", side = 3, adj = 0, line = -1.25, font = 2)
            if(nameVariable=="tos") add_panel_letter("  n", side = 3, adj = 0, line = -1.25, font = 2)
          } 
          
          # Plot legend only
          legend.lab=legend.lab_DeltaDelta
          image.plot.OCE(long,lat,z,zlim=ZLIM,
                        col=col,
                        plotOnlyPalette=TRUE,
                        fullpagePalette=TRUE,
                        posPalette=1,
                        legend.lab = legend.lab,
                        maiPalette=maiPalette,
                        cex.axis=cex.axis,
                        cex.legendPalette=cex.legendPalette,
                        lengthTCKlegend=lengthTCKlegend,
                        legend.lineDrawPalette=legend.lineDrawPalette)
          
          
          
          
          


          # Last panel (bars)
          if(DeltaTwarming==2 & ssp=="ssp585") # Defined (above) only in this case 
          {
            matrixStat=array(NA,dim=c(length(long),
                            length(lat),
                            length(iSingleEnsembleMember)))
            for(iModel in 1:length(iSingleEnsembleMember)) matrixStat[,,iModel]=MEANdelta[[nameVariableToPlot]][[iSingleEnsembleMember[iModel]]]
            #
            mapMax=apply(matrixStat, c(1, 2), max)
            mapMin=apply(matrixStat, c(1, 2), min)
            #
            #print("This is correct, I compute the metric in the same way as done above")
            # MAX
            if(nameVariable=="fwi" | nameVariable=="pr")
            {
              regriddedForMean=regrid_nearestGridPoint_onRelevantArea(mapMax)
              metricMax=weighted.mean(w=areaGridPointsKM2_regriddedForMean[which(MaskMetricPoints_Binary==1)],regriddedForMean[which(MaskMetricPoints_Binary==1)],na.rm=TRUE) 
            }
            if(nameVariable=="mrso") metricMax=weighted.mean(w=areaGridPointsKM2[ilong_ilat_indexVector],mapMax[ilong_ilat_indexVector],na.rm=TRUE) #ok, identical(ilong_ilat_indexVector,ilong_ilat_indexVector_cropRegions)
            if(nameVariable=="tasmax") metricMax=weighted.mean(w=areaGridPointsKM2[iSelectedRegion],mapMax[iSelectedRegion],na.rm=TRUE)
            if(nameVariable=="tos")
            {
              #alreadyDefinedAbove: iFisheriesSelectedRegion=which(landLogicalNotExtended==1)
              metricMax=weighted.mean(w=areaGridPointsKM2[iFisheriesSelectedRegion],mapMax[iFisheriesSelectedRegion],na.rm=TRUE)
            }
            #
            #
            # MIN
            if(nameVariable=="fwi" | nameVariable=="pr")
            {
              regriddedForMean=regrid_nearestGridPoint_onRelevantArea(mapMin)
              metricMin=weighted.mean(w=areaGridPointsKM2_regriddedForMean[which(MaskMetricPoints_Binary==1)],regriddedForMean[which(MaskMetricPoints_Binary==1)],na.rm=TRUE) 
            }
            if(nameVariable=="mrso") metricMin=weighted.mean(w=areaGridPointsKM2[ilong_ilat_indexVector],mapMin[ilong_ilat_indexVector],na.rm=TRUE) #ok, identical(ilong_ilat_indexVector,ilong_ilat_indexVector_cropRegions)
            if(nameVariable=="tasmax") metricMin=weighted.mean(w=areaGridPointsKM2[iSelectedRegion],mapMin[iSelectedRegion],na.rm=TRUE)
            if(nameVariable=="tos")
            {
              #alreadyDefinedAbove: iFisheriesSelectedRegion=which(landLogicalNotExtended==1)
              metricMin=weighted.mean(w=areaGridPointsKM2[iFisheriesSelectedRegion],mapMin[iFisheriesSelectedRegion],na.rm=TRUE)
            }
            #
            metricMax-metricMin
            
            par(mar=c(3.6, 2, 3.35, 13)) 
            # Defined earlier
            uncertainty
            uncertainty[[2]]=metricMax-metricMin
            # Keep only +2 level and the new one 
            uncertainty[3:length(uncertainty)]=NA
            #
            #
            #
            uncertaintyLabel[[1]]=paste("",DeltaTwarming,"°C\nSpatially\ncoherent",sep="")
            uncertaintyLabel[[2]]=paste("",DeltaTwarming,"°C\nSpatially\nincoherent",sep="")
            uncertaintyLabel[3:length(uncertaintyLabel)]=NA
            
            # Shift
            uncertainty[[4]]=uncertainty[[2]]
            uncertainty[[2]]=uncertainty[[1]]
            uncertainty[[1]]=NA
            uncertainty[[3]]=NA
            uncertaintyLabel[[4]]=uncertaintyLabel[[2]]
            uncertaintyLabel[[2]]=uncertaintyLabel[[1]]
            uncertaintyLabel[[1]]=NA
            uncertaintyLabel[[3]]=NA

            YLIM=c(0,max(uncertainty,na.rm=TRUE))
            colMD=t_col(colMDbase, perc = 8)
            custom_barplot(uncertainty, names = uncertaintyLabel, width = 0.75, xlab = "", ylab = YLAB, ylim=YLIM, main = "",col=c(NA,colMD,NA,"#66a61e"))
            #
            if(nameVariable=="pr") title(expression(paste("    Model differences")),line=1)
            if(nameVariable=="mrso") title(expression(paste("    Model differences")),line=1)
            if(nameVariable=="fwi") title(expression(paste("    Model differences")),line=1)
            if(nameVariable=="tasmax") title(expression(paste("    Model differences")),line=1)
            if(nameVariable=="tos") title(expression(paste("    Model differences")),line=1)
            #
            if(nameVariable=="pr") add_panel_letter("c", side = 3, adj = 0, line = 0.55, font = 2)
            if(nameVariable=="mrso") add_panel_letter("f", side = 3, adj = 0, line = 0.55, font = 2)
            if(nameVariable=="fwi") add_panel_letter("i", side = 3, adj = 0, line = 0.55, font = 2)
            if(nameVariable=="tasmax") add_panel_letter("l", side = 3, adj = 0, line = 0.55, font = 2)
            if(nameVariable=="tos") add_panel_letter("o", side = 3, adj = 0, line = 0.55, font = 2)


            # Save numbers for paper in text file [this add text to the already avaialble file!]
            {
              # Define the file path
              file_path <- paste0(directoryIMG, "/numbersPaper_", nameExperiment, "_", ssp, ".txt")
            


              # Extract the uncertainties
              uncertainty_at2_incoerent <- uncertainty[[4]]
              uncertainty_at2_coerent <- uncertainty[[2]]
              uncertainty_ratio <- uncertainty_at2_incoerent / uncertainty_at2_coerent
              uncertainty_diffPercentage <- 100*(uncertainty_at2_incoerent - uncertainty_at2_coerent)/uncertainty_at2_coerent

              # Write on top of what there is already in the file
              # Open a connection to append the second set of values
              con <- file(file_path, open = "a")  # Open file in append mode
              writeLines(
                c(
                  "",
                  "",
                  paste("uncertainty_at2_coerent:", uncertainty_at2_coerent),
                  paste("uncertainty_at2_incoerent:", uncertainty_at2_incoerent),
                  paste("uncertainty_at2_incoerent / uncertainty_at2_coerent:", uncertainty_ratio),
                  paste("uncertainty_diffPercentage [100*(uncertainty_at2_incoerent - uncertainty_at2_coerent)/uncertainty_at2_coerent]:", uncertainty_diffPercentage)
                ),
                con
              )
              close(con)  # Close the file connection



            }



          }
    
          
        }
        dev.off()
      }
      

      # Figure ExtendedDataFigure5 (for each sector this is plotted separately)
      #
      {
        if (nameVariable %in% c("pr", "fwi", "mrso")) # <- For paper, this image is only used for the three main sectors
        {
          ncol=3 # con 2 esce male
          nrow=1
          jpeg(file=paste(directoryIMG,"/ExtendedDataFigure5_",nameExperiment,"_",ssp,".jpeg",sep=""),
              width=ncol*widthPerPanel,
              height=nrow*heightPerPanel,
              units="px",res=RESpng,
              quality = 100) 
          {  
            par(family = "Helvetica")   # add this to follow Nature guidelines on font

            {
              quartetto=c(4,1,2,4,
                          4,3,3,4)
              nf <- layout(matrix(c(quartetto), 
                                  nrow=2, byrow=TRUE),
                          heights=c(
                            heightPerPanel*(1-fractionPalette),
                            heightPerPanel*fractionPalette),
                            widths=c(widthPerPanel/2,widthPerPanel,widthPerPanel,widthPerPanel/2))
            }
            
            #temporary 
            landLogicalNotExtended=landLogicalExtended
            if(nameVariable=="pr" | nameVariable=="fwi") SmoothRegrid=FALSE
            if(nameVariable=="mrso") SmoothRegrid=SmoothRegrid
            if(nameVariable=="tasmax") SmoothRegrid=SmoothRegrid
            if(nameVariable=="tos") SmoothRegrid=SmoothRegrid
            


            
            

            ZLIM=ZLIM_deviation
            col=col_deviation
            for(DeltaTwarmingAdditionalForGridPointDeviation in c(3,4))
            {
              # RESTORE multimodelMean at an extreme warming level of interest
              MMmeanDelta_extra=MMmeanDelta[[nameVariableToPlot]]*NA #just to define it, as it does not define it otherwise (if not in the if)
              if(DeltaTwarming==2 & ssp=="ssp585")
              {
                {
                  print("If code stops here, most likely you have not yet run the other Warming Levels!")
                  tryCatch({
                    restore.session(file=paste(directorySaveOut,
                                              "/001_output_", DeltaTwarmingAdditionalForGridPointDeviation, "K_info",
                                              "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                                              "_PlusXdegExp",DeltaTwarmingAdditionalForGridPointDeviation,
                                              subsetFileName,
                                              "_ssp",ssp,
                                              "_v2.Rdata",sep=""))
                  }, error=function(e){})
                  tryCatch({
                    MMmeanDelta_extra=NA 
                    MMmeanDelta_extra=get(paste0("MMmeanDelta_", DeltaTwarmingAdditionalForGridPointDeviation, "K"))
                  }, error=function(e){})
                }
              }

              {
                z=mapTopQuantile-MMmeanDelta_extra[[nameVariableToPlot]]
                #
                main=expression(paste(bold("(a)")," Spatially incoherent High indic., relative to MMM at +X"))
                #
                if(DeltaTwarmingAdditionalForGridPointDeviation==3) main=expression(paste("   Sp. incoher. High impact-driver, relative to MMM at +3°C")) #Spaces added so as to ansure text is not attached in two panels
                if(DeltaTwarmingAdditionalForGridPointDeviation==4) main=expression(paste("      Sp. incoher. High impact-driver, relat. to MMM at +4°C"))
                #
                if(nameVariable=="pr" | nameVariable=="fwi")
                {
                  zRegriddedForPlot=regrid_nearestGridPoint_onRelevantArea(z)
                  plotPanel(longMaskMetric,latMaskMetric,zRegriddedForPlot,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                }
                if(nameVariable=="mrso")
                {
                  if(SmoothRegrid==FALSE) z[-c(ilong_ilat_indexVector_cropRegions)]=NA #condition useful only for smoothgrid FALSE
                  plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                }   
                if(nameVariable=="tasmax")
                {
                  if(SmoothRegrid==FALSE) z[-c(iSelectedRegion)]=NA #condition useful only for smoothgrid FALSE
                  plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                }
                if(nameVariable=="tos")
                {
                  if(SmoothRegrid==FALSE) z[which(landLogicalNotExtended==0)]=NA
                  plotPanel(long,lat,z,ZLIM,col,main,legend.lab,plotPalette=FALSE)
                }


                # Add letters to panels
                if(nameVariable=="pr" & DeltaTwarmingAdditionalForGridPointDeviation==3) add_panel_letter("a", side = 3, adj = 0, line = -1.25, font = 2)
                if(nameVariable=="pr" & DeltaTwarmingAdditionalForGridPointDeviation==4) add_panel_letter("  b", side = 3, adj = 0, line = -1.25, font = 2)
                #
                if(nameVariable=="mrso" & DeltaTwarmingAdditionalForGridPointDeviation==3) add_panel_letter("c", side = 3, adj = 0, line = -1.25, font = 2)
                if(nameVariable=="mrso" & DeltaTwarmingAdditionalForGridPointDeviation==4) add_panel_letter("  d", side = 3, adj = 0, line = -1.25, font = 2)
                #
                if(nameVariable=="fwi" & DeltaTwarmingAdditionalForGridPointDeviation==3) add_panel_letter("e", side = 3, adj = 0, line = -1.25, font = 2)
                if(nameVariable=="fwi" & DeltaTwarmingAdditionalForGridPointDeviation==4) add_panel_letter("  f", side = 3, adj = 0, line = -1.25, font = 2)
                #
                if(nameVariable=="tasmax" & DeltaTwarmingAdditionalForGridPointDeviation==3) add_panel_letter("g", side = 3, adj = 0, line = -1.25, font = 2)
                if(nameVariable=="tasmax" & DeltaTwarmingAdditionalForGridPointDeviation==4) add_panel_letter("  h", side = 3, adj = 0, line = -1.25, font = 2)
                #
                if(nameVariable=="tos" & DeltaTwarmingAdditionalForGridPointDeviation==3) add_panel_letter("i", side = 3, adj = 0, line = -1.25, font = 2)
                if(nameVariable=="tos" & DeltaTwarmingAdditionalForGridPointDeviation==4) add_panel_letter("  j", side = 3, adj = 0, line = -1.25, font = 2)

              }
              
            }
            
  
            
            # Plot legend only
            legend.lab=legend.lab_DeltaDelta
            image.plot.OCE(long,lat,z,zlim=ZLIM,
                          col=col,
                          plotOnlyPalette=TRUE,
                          fullpagePalette=TRUE,
                          posPalette=1,
                          legend.lab = legend.lab,
                          maiPalette=maiPalette,
                          cex.axis=cex.axis,
                          cex.legendPalette=cex.legendPalette,
                          lengthTCKlegend=lengthTCKlegend,
                          legend.lineDrawPalette=legend.lineDrawPalette)
            

                
      
            
          }
          dev.off()
        }

      }
      
    }


    
    


    # Figure ExtendedDataFigure11 (for each sector this is plotted separately) [computations + plot]
    #
    # Plot ssp245 vs ssp585
    if(ssp=="ssp585")
    {
      sspAdditional="ssp245"
      { 
        
        # Computations for Figure ExtendedDataFigure11
        {
          ListModelsHERE=list()
          ListModels_ripHERE=list()
          value=list()
          

          # ssp585
          issp=1
          #
          value[[issp]]=unlist(MEANdelta[[nameMetric]])[iSingleEnsembleMember]
          ListModelsHERE[[issp]]=unlist(ListModels)[iSingleEnsembleMember]
          ListModels_ripHERE[[issp]]=unlist(lapply(filesSelected, function(x) paste(strsplit(x, "_")[[1]][6], collapse = "_")))[iSingleEnsembleMember] #select sixth word
    
          

          # ssp245
          issp=2
          #
          print("If code stops here, most likely you have not yet run and saved the ssp245 output")
          tryCatch({
          restore.session(file=paste(directorySaveOut,
                            "/001_output_", DeltaTwarming, "K_info",
                            "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                            "_PlusXdegExp",DeltaTwarming,
                            subsetFileName,
                            "_ssp",sspAdditional,
                            "_v2.Rdata",sep=""))
          }, error=function(e){})
          MEANdelta_extra=NA
          iSingleEnsembleMember_extra=NA
          ListModels_extra=NA
          ListModels_rip_extra=NA
          #
          MEANdelta_extra=get(paste0("MEANdelta_", DeltaTwarming, "K"))
          iSingleEnsembleMember_extra=get(paste0("iSingleEnsembleMember_", DeltaTwarming, "K"))
          ListModels_extra=get(paste0("ListModels_", DeltaTwarming, "K"))
          ListModels_rip_extra=get(paste0("ListModels_rip_", DeltaTwarming, "K"))
          #
          value[[issp]]=unlist(MEANdelta_extra[[nameMetric]])[iSingleEnsembleMember_extra]
          ListModelsHERE[[issp]]=unlist(ListModels_extra)[iSingleEnsembleMember_extra]
          ListModels_ripHERE[[issp]]=unlist(ListModels_rip_extra)[iSingleEnsembleMember_extra]
          

          value
          ListModelsHERE
          ListModels_ripHERE



          # Combine fdata of the two SSPs 
          {
            # Combine all the models into a single vector
            all_models <- unique(unlist(ListModelsHERE))

            # Create an empty dataframe
            df <- data.frame(models = character(), ripValue1 = character(), ripValue2 = character(), value1 = numeric(), value2 = numeric(), stringsAsFactors = FALSE)

            # Iterate over each model
            for (model in all_models) {
              # Find the index of the model in each list or use NA if the model is not present
              index1 <- match(model, ListModelsHERE[[1]])
              index2 <- match(model, ListModelsHERE[[2]])

              # Create a new row for the model in the dataframe
              row <- data.frame(models = model,
                                ripValue1 = ifelse(is.na(index1), NA, ListModels_ripHERE[[1]][index1]), 
                                ripValue2 = ifelse(is.na(index2), NA, ListModels_ripHERE[[2]][index2]),
                                value1 = ifelse(is.na(index1), NA, value[[1]][index1]),
                                value2 = ifelse(is.na(index2), NA, value[[2]][index2]))

              # Append the row to the dataframe
              df <- rbind(df, row)
            }
          }
          print(df)
        }




      


        
        # Figure ExtendedDataFigure11 (for each sector this is plotted separately) 
        ncol=1
        nrow=1
        jpeg(file=paste(directoryIMG,"/ExtendedDataFigure11_FigureS4_",nameExperiment,"_",ssp,"_",sspAdditional,".jpeg",sep=""),
            width=ncol*widthPerPanel*1.8,
            height=nrow*widthPerPanel*1.8,
            units="px",res=RESpng)
        {
          par(family = "Helvetica")   # add this to follow Nature guidelines on font

          x=df$value1#[,2]
          y=df$value2#[,3]
          
          if(nameVariable=="pr") main=expression(paste("   ",Delta,"Rx5day over highly populated areas (%)"))
          if(nameVariable=="mrso") main=expression(paste("   ",Delta," Drought frequency over breadbaskets (%)"))
          if(nameVariable=="fwi") main=expression(paste("   ",Delta,"FWIx over forests"))
          if(nameVariable=="tasmax") main=expression(paste("   ",Delta,"TXx over low-income countries"," (°C"^"",")"))
          if(nameVariable=="tos") main=expression(paste("   ",Delta,"SSText"," over fisheries (°C"^"",")"))

          
          ssp_label=expression(paste("f under ",ssp))
          sspAdditional_label=expression(paste("f under ",sspAdditional))
          if(ssp=="ssp585") ssp_label=expression(paste("f under ","SSP5-8.5"))
          if(sspAdditional=="ssp245") sspAdditional_label=expression(paste("f under ","SSP2-4.5"))
          XYlim=range(c(x,y),na.rm=TRUE)
          plot(x,y,
            xlab=ssp_label,
            ylab=sspAdditional_label, 
            xlim=XYlim,
            ylim=XYlim,
            main=main,
            col="white",
            cex.main = 1.6,    # title size
            cex.lab  = 1.5,    # axis labels
            cex.axis = 1.3)    # tick labels
          lines(c(-10e10,10e10),c(-10e10,10e10),col="grey70",lwd=2)

          if(nameVariable=="pr") add_panel_letter("a", side = 3, adj = -0.17, line = 1.2, font = 2, cex=2.3)
          if(nameVariable=="mrso") add_panel_letter("b", side = 3, adj = -0.17, line = 1.2, font = 2, cex=2.3)
          if(nameVariable=="fwi") add_panel_letter("c", side = 3, adj = -0.17, line = 1.2, font = 2, cex=2.3)
          if(nameVariable=="tasmax") add_panel_letter("d", side = 3, adj = -0.17, line = 1.2, font = 2, cex=2.3)
          if(nameVariable=="tos") add_panel_letter("e", side = 3, adj = -0.17, line = 1.2, font = 2, cex=2.3)



          


          # Add vertical lines for points only in x
          x_only_lines <- x[!is.na(x) & is.na(y)]  # Extract x values that are not NA and y values that are NA
          y_lim <- range(y, na.rm = TRUE)  # Get the y-axis limits
          points(x_only_lines, rep(min(XYlim)-0.025*(XYlim[2]-XYlim[1]),length(x_only_lines)),col = "grey",pch=19)  # Add vertical lines for x_only_lines

          # Add horizontal lines for points only in y
          y_only_lines <- y[!is.na(y) & is.na(x)]  # Extract y values that are not NA and x values that are NA
          x_lim <- range(x, na.rm = TRUE)  # Get the x-axis limits
          points(rep(min(XYlim)-0.025*(XYlim[2]-XYlim[1]),length(y_only_lines)),y_only_lines, col = "grey",pch=19)  # Add vertical lines for x_only_lines


          points(x,y)
        }
        dev.off()
        

      }
    }


  }
}
#### END








##################################################################################################################################
#### START Saving Info at +3K and +4K of global warming for plot in case at +2K. 
#### It also saves +2K for plotting results across multiple sectors in a unique plot (that is, ExtendedDataFigure9 and ExtendedDataFigure10), which is obtained via routine (crossSectorialCorrelation_014.5_v2, started automatically at the end via bash script)
{
  print("Save data")
  dir.create(file.path(directorySaveOut), showWarnings = FALSE)  
  if (ssp == "ssp585" | (ssp == "ssp245" & DeltaTwarming==2)) { #the latter is needed to compare resutls at deltaT=2 for different ssp scenarios
    assign(paste0("ListModels_", DeltaTwarming, "K"), ListModels, envir = .GlobalEnv)
    assign(paste0("MMmeanDelta_", DeltaTwarming, "K"), MMmeanDelta, envir = .GlobalEnv)
    assign(paste0("MEANdelta_", DeltaTwarming, "K"), MEANdelta, envir = .GlobalEnv)
    assign(paste0("iSingleEnsembleMember_", DeltaTwarming, "K"), iSingleEnsembleMember, envir = .GlobalEnv)

    # Extract rip of the models so that later in file correlation I can also print the table f the models/rip used for the supplementary information
    ListModels_rip=unlist(lapply(filesSelected, function(x) paste(strsplit(x, "_")[[1]][6], collapse = "_"))) #select sixth word
    assign(paste0("ListModels_rip_", DeltaTwarming, "K"), ListModels_rip, envir = .GlobalEnv)
    
    tryCatch({ 
      objects_to_save <- c(
        paste0("ListModels_", DeltaTwarming, "K"),
        paste0("MMmeanDelta_", DeltaTwarming, "K"),
        paste0("MEANdelta_", DeltaTwarming, "K"),
        paste0("iSingleEnsembleMember_", DeltaTwarming, "K"),
        paste0("ListModels_rip_", DeltaTwarming, "K")
      )
      
      save(list = objects_to_save,
            file = paste(directorySaveOut,
                        "/001_output_", DeltaTwarming, "K_info",
                        "_preindustrialPeriod", preindustrialPeriod[1], "-", preindustrialPeriod[2],
                        "_PlusXdegExp", DeltaTwarming,
                        subsetFileName,
                        "_ssp", ssp,
                        "_v2.Rdata", sep = ""))
    }, error = function(e) {})
  }
  print("End Job")
}
#### END