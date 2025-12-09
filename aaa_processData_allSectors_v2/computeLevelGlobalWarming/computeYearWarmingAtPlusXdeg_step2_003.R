#!/usr/bin/env Rscript

# Run from the bash with Rscript computeYearWarmingAtPlusXdeg_step2_003.R

# This routine computes, for different models, the timing of reach of a warming level under a given historical-SSP scenario combination; result is stored in a RData file. 
# This is executed for differnet SSP and wamring levels, resulting in mutiple RData files. 



sspList=c("ssp245","ssp585")
preindustrialPeriod=c(1851,1900)
LengthFutureWindow=30 #years
DeltaTwarmingList=c(2,2.5,3,4)

library(ncdf4)
library(ncdf4.helpers)
library(maps)
library(fields)
library(RColorBrewer)
library(zoo)

for(ssp in sspList)
{
  for(DeltaTwarming in DeltaTwarmingList)
  {
    directoryData=paste("/data/compoundx/cmip6/processed/historical_",ssp,"/year/tas_forWarmingLevels_v2.1/",sep="")
    files=list.files(path = directoryData)
    ListModels=unlist(lapply(files, function(x) strsplit(x, "_")[[1]][3])) #Select third word
    ListModels=unlist(lapply(files, function(x) paste(strsplit(x, "_")[[1]][c(3,6)], collapse = "_"))) #select first 3 and 6th words
    ListModels
    files

    print(DeltaTwarming)
    
    # For individual model, 
    # (1) read time series global temperature, 
    # (2) compute the average over LengthFutureWindow years period
    # (3) and then select the LengthFutureWindow years period with +Xdegree of warming relative to preindustrial period
    #
    data=list()
    dataAverageWindow=list()
    yearStartWindowPlusXdeg=list()
    warmingSelected=list()
    for(iModel in 1:length(ListModels))
    { 
      print(paste("DeltaTwarming:",DeltaTwarming," –– Model: ",iModel," /",length(ListModels)))
      {
        nc <- nc_open(paste(directoryData,files[iModel],sep=""), readunlim=FALSE )
        #print(nc)
        
        dateDataU=nc.get.time.series(nc)
        
        names(nc$var)
        nameVariable="tas"
        dataU=ncvar_get(nc, nameVariable)
        dataU=dataU-273.15
        data[[iModel]]=data.frame(date=as.numeric(substr(dateDataU,1,4)),
                                  T=dataU)
        
        nc_close(nc)
      }
      dataAverageWindow[[iModel]]=data.frame(date=data[[iModel]]$date,T=rollmean(data[[iModel]]$T,LengthFutureWindow,align="left",fill=NA))
 
      
      iPreindustrialPeriod=which(data[[iModel]]$date >= preindustrialPeriod[1] & data[[iModel]]$date <= preindustrialPeriod[2] )
      NyearsPreindustrial=preindustrialPeriod[2]-preindustrialPeriod[1]+1
      if(length(iPreindustrialPeriod) == NyearsPreindustrial)
      {
        Tpreindustrial=mean(data[[iModel]]$T[iPreindustrialPeriod])
        dataAverageWindow[[iModel]]$T=dataAverageWindow[[iModel]]$T-Tpreindustrial
        
        iYearPlusXdeg=which(dataAverageWindow[[iModel]]$T>=DeltaTwarming)[1]
        # IMPORTANT: Note that this already automatically assignes NA if the model does not reach wamring level because iYearPlusXdeg=NA.
        
        warmingSelected[[iModel]]=dataAverageWindow[[iModel]]$T[iYearPlusXdeg]
        if(is.na(warmingSelected[[iModel]])) warmingSelected[[iModel]]="not reached"
        yearStartWindowPlusXdeg[[iModel]]=dataAverageWindow[[iModel]]$date[iYearPlusXdeg]
      }
      else
      {
        warmingSelected[[iModel]]="not enough data in preindustrial" 
        yearStartWindowPlusXdeg[[iModel]]=NA
      }
      print(yearStartWindowPlusXdeg[[iModel]])
    }
    yearStartWindowPlusXdeg
    cbind(unlist(ListModels),unlist(yearStartWindowPlusXdeg),unlist(warmingSelected))
    
    ListModelsTas=ListModels
    filesTas=files
    readMe="Potenitlaly there can be models with NA, because that that model did not have data for the reference preindustrial period" #this will be taken into account later when reading the wamirng level for next analyses
    # -> Of course, this is in addition to NA that simply signals that the warming level is not reached.
    #
    #
    directorySaveOut="/home/bevacqua/globalStorylines/aaa_processData_allSectors_v2/computeLevelGlobalWarming/savedOutputR_v2.1"
    dir.create(file.path(directorySaveOut), showWarnings = FALSE)  
    tryCatch({
      save(yearStartWindowPlusXdeg,
          warmingSelected,
          ListModelsTas,
          filesTas,
          readMe,
          file=paste(directorySaveOut,
                      "/003_output_YearWithPlus",DeltaTwarming,"degree",
                      "_preindustrialPeriod",preindustrialPeriod[1],"-",preindustrialPeriod[2],
                      "_LengthFutureWindow",LengthFutureWindow,
                      "_ssp",ssp,
                      "_yearstart_v2.1.Rdata",sep=""))
    }, error=function(e){})
  }
}

print("Finished job")
print(c(Sys.time()))