#! /bin/bash
#
# Run the COCO experiment of the paper and create its report and figures.
#
# usage: coco-experiment.sh <coco-folder> <coco-type> [output-folder]
#
#   coco-folder    has images/<12-digit id>.jpg and annotations/instances_<coco-type>.json
#   coco-type      val2017
#   output-folder  default: output/report
#
#   GF_APPS        folder with the programs, default: the ones of dev/docker/build.sh
#   JOBS           images to compute at the same time
#
# Images that are already in the output folder are not computed again.

SCRIPT_PATH="$( cd $(dirname "${BASH_SOURCE[0]}") && pwd )"
PROJECT_PATH="$( cd "${SCRIPT_PATH}" && cd ../.. && pwd )"

source "${SCRIPT_PATH}/ids.sh"

COCO_DATA_DIR="${1}"
COCO_DATA_TYPE="${2}"
OUTPUT_FOLDER="$(realpath -m "${3:-${SCRIPT_PATH}/output/report}")"

APPS="${GF_APPS:-${PROJECT_PATH}/install/docker/v0.2.10/bin}"
JOBS="${JOBS:-$(( ($(nproc) + 3) / 4 ))}"

if [ ! -d "${COCO_DATA_DIR}/images" ] || [ ! -x "${APPS}/gf-segmentation" ]
then
  sed -n '3,15s/^# \?//p' "${BASH_SOURCE[0]}"
  exit 1
fi

CONTOUR_CORRECTION_OUTPUT_DIR="${OUTPUT_FOLDER}/temp"

#Call a function with each image id and the other arguments
function for_each_image()
{
  FUNCTION="${1}"
  shift
  export SCRIPT_PATH OUTPUT_FOLDER CONTOUR_CORRECTION_OUTPUT_DIR APPS IT N O g G a R h
  export -f "${FUNCTION}"
  echo ${IDS} | tr ' ' '\n' | xargs -P "${JOBS}" -I{} bash -c 'set -e; printf "%s: image id %s\n" "$0" "$1"; "$0" "$@"' "${FUNCTION}" {} "$@"
}

IT=20
N=3
O=4
g=1
G=1
a=0.001
R=5
h=1.0

function restore_gc_object(){
  #The seeds of the paper
  python3 "${SCRIPT_PATH}/python-scripts/gc-objects.py" restore "${SCRIPT_PATH}/inputs" \
  "${COCO_DATA_DIR}/images" "${OUTPUT_FOLDER}/interactive-seg" ${IDS} || exit 1
}

function create_gc_object(){
  #To draw new seeds
  INTERACTIVE_SEG_APP="${SCRIPT_PATH}/util-apps/interactive-seg.sh"

  for ID in ${IDS}
  do
    PADDED_ID="$(printf "%012d" ${ID})"
    ${INTERACTIVE_SEG_APP} -I "${COCO_DATA_DIR}/images/${PADDED_ID}.jpg" -i${IT} \
    -j5 -R${R} -r${R} -O${O} -g${g} -G${G} -a${a} -H morphology -N${N} \
    "${OUTPUT_FOLDER}/interactive-seg"
  done
}

function segment()
{
  ID="${1}"
  RADIUS="${2}"

  PADDED_ID="$(printf "%012d" ${ID})"
  GC_OBJECT="${OUTPUT_FOLDER}/interactive-seg/${PADDED_ID}/gc-object.xml"
  IMAGE_OUTPUT_DIR="${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}"
  mkdir -p "${IMAGE_OUTPUT_DIR}"

  if [ ! -f "${IMAGE_OUTPUT_DIR}/noData/mask-seg.png" ]
  then
    "${APPS}/gf-segmentation" "${GC_OBJECT}" "${IMAGE_OUTPUT_DIR}/noData" -i${IT} -j5 -N${N} -R${RADIUS} -r${RADIUS} -O${O} -g0 -G0 -a${a}
  fi
  if [ ! -f "${IMAGE_OUTPUT_DIR}/withData/mask-seg.png" ]
  then
    "${APPS}/gf-segmentation" "${GC_OBJECT}" "${IMAGE_OUTPUT_DIR}/withData" -i${IT} -j5 -N${N} -R${RADIUS} -r${RADIUS} -O${O} -g${g} -G${G} -a${a}
  fi
  if [ ! -f "${IMAGE_OUTPUT_DIR}/gc-mask-seg.png" ]
  then
    "${APPS}/export-seg-mask" "${GC_OBJECT}" "${IMAGE_OUTPUT_DIR}/gc-mask-seg.png" 5
  fi
}

function run_contour_correction()
{
  for_each_image segment ${R}
}

function extra_contour_correction()
{
  #To illustrate how the result can be improved by tuning the parameters accordingly
  cp -rT "${OUTPUT_FOLDER}/interactive-seg/000000044699" "${OUTPUT_FOLDER}/interactive-seg/000000200000"

  segment 200000 3
  IDS="${IDS} 200000"
}

function compute_metrics()
{
  mkdir -p "${OUTPUT_FOLDER}/data"
  INPUT_STR=""
  for ID in ${IDS}
  do
    PADDED_ID="$(printf "%012d" ${ID})"
    INPUT_STR="${INPUT_STR} $ID \
    ${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/withData/mask-seg.png \
    ${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/noData/mask-seg.png \
    ${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/gc-mask-seg.png"
  done

  python3 ${SCRIPT_PATH}/python-scripts/compute-metrics.py ${COCO_DATA_DIR} \
  ${COCO_DATA_TYPE} \
  "${OUTPUT_FOLDER}/data/precision-recall-metrics.csv" \
  ${INPUT_STR}
}

function correction_report_of_image(){
  ID="${1}"
  CORRECTION_REPORT="${APPS}/correction-report"
  IMAGE_DATA_DIR="${OUTPUT_FOLDER}/data/${ID}"
  mkdir -p "${IMAGE_DATA_DIR}"

  IMAGE_OUTPUT_DIR="${CONTOUR_CORRECTION_OUTPUT_DIR}/$(printf "%012d" ${ID})"
  #DGtal does not read png
  GC_MASK_PATH="${IMAGE_OUTPUT_DIR}/gc-mask-seg.pgm"
  CC_MASK_PATH="${IMAGE_OUTPUT_DIR}/withData/mask-seg.pgm"
  convert "${GC_MASK_PATH%.pgm}.png" "${GC_MASK_PATH}"
  convert "${CC_MASK_PATH%.pgm}.png" "${CC_MASK_PATH}"

  VALUES="${ID}"
  for PROPERTY in inflection elastica
  do
    for MASK_PATH in "${GC_MASK_PATH}" "${CC_MASK_PATH}"
    do
      VALUES="${VALUES},$("${CORRECTION_REPORT}" -i"${MASK_PATH}" -h${h} -e${R} -p"${PROPERTY}")"
    done
  done
  VALUES="${VALUES},$("${CORRECTION_REPORT}" -i"${GC_MASK_PATH}" -I"${CC_MASK_PATH}" -p"area-diff")"
  echo "${VALUES}" > "${IMAGE_OUTPUT_DIR}/correction-report.csv"

  #Tangent profile
  "${CORRECTION_REPORT}" -i"${GC_MASK_PATH}" -h${h} -e${R} -p"tangent" -o"${IMAGE_DATA_DIR}/tangent-profile-gc.txt"
  "${CORRECTION_REPORT}" -i"${CC_MASK_PATH}" -h${h} -e${R} -p"tangent" -o"${IMAGE_DATA_DIR}/tangent-profile-cc.txt"

  for PROFILE in gc cc
  do
    python3 "${SCRIPT_PATH}/python-scripts/plot-tangent-profile.py" "${IMAGE_DATA_DIR}/tangent-profile-${PROFILE}.txt" "${IMAGE_DATA_DIR}/tangent-profile-${PROFILE}.png"
  done
}

function correction_report(){
  for_each_image correction_report_of_image

  REPORT_FILE="${OUTPUT_FOLDER}/data/correction-report.csv"
  echo "id,inflection-gc,inflection-cc,elastica-gc,elastica-cc,area-similarity" > "${REPORT_FILE}"
  for ID in ${IDS}
  do
    cat "${CONTOUR_CORRECTION_OUTPUT_DIR}/$(printf "%012d" ${ID})/correction-report.csv" >> "${REPORT_FILE}"
  done
}

function create_plots()
{
  SCATTER_PLOT_APP="${SCRIPT_PATH}/python-scripts/scatter-box-plot.py"
  python3 ${SCATTER_PLOT_APP} \
  "${OUTPUT_FOLDER}/data/precision-recall-metrics.csv" \
  "${OUTPUT_FOLDER}/data/correction-report.csv" \
  "${OUTPUT_FOLDER}/data"
}

function create_report(){
  mkdir -p "${OUTPUT_FOLDER}/data"

  for ID in ${IDS}
  do
    PADDED_ID="$(printf "%012d" ${ID})"
    cp "${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/noData/corrected-seg.png" "${OUTPUT_FOLDER}/data/${ID}/corrected-seg-without-data.png"
    cp "${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/withData/corrected-seg.png" "${OUTPUT_FOLDER}/data/${ID}/corrected-seg-with-data.png"
    cp "${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/withData/gc-seg.png" "${OUTPUT_FOLDER}/data/${ID}/gc-seg.png"
  done

  python3 "${SCRIPT_PATH}/instance-generator/generator.py" "${COCO_DATA_DIR}" "${COCO_DATA_TYPE}" "${OUTPUT_FOLDER}" ${IDS}
}

function running_time_table(){
  HIGHEST_MSEC=0
  LOWEST_MSEC=100000
  AVERAGE_MSEC=0
  PER_ITERATION_MSEC=0
  N_IDS=0
  for ID in ${IDS}
  do
    PADDED_ID="$(printf "%012d" ${ID})"
    ENERGY_FILE="${CONTOUR_CORRECTION_OUTPUT_DIR}/${PADDED_ID}/withData/energy.txt"
    TIME=$(grep "Execution time:"  "${ENERGY_FILE}" | cut -d":" -f2)
    MSEC=$(echo ${TIME} | grep -Po "\d+(?=ms)" )

    if [ $LOWEST_MSEC -gt $MSEC ]
    then
      LOWEST_MSEC=$MSEC
    fi

    if [ $HIGHEST_MSEC -lt $MSEC ]
    then
      HIGHEST_MSEC=$MSEC
    fi

    AVERAGE_MSEC=$(( $AVERAGE_MSEC + $MSEC))
    N_ID=$(($N_ID+1))
  done

  AVERAGE_MSEC=$(python3 -c "print($AVERAGE_MSEC / $N_ID)")
  PER_ITERATION_MSEC=$(python3 -c "print($AVERAGE_MSEC / 20)")
  echo "HIGHEST MSEC: $HIGHEST_MSEC"
  echo "LOWEST MSEC: $LOWEST_MSEC"
  echo "AVERAGE MSEC: $AVERAGE_MSEC"
  echo "AVERAGE MSEC PER ITERATION: $PER_ITERATION_MSEC"
}

function copy_paper_figures(){
  KITE="${OUTPUT_FOLDER}/data/7784"
  MOTO="${OUTPUT_FOLDER}/data/102331"
  GIRAFFE="${OUTPUT_FOLDER}/data/17031"
  BASEBALL="${OUTPUT_FOLDER}/data/123213"
  SHEEP_R5="${OUTPUT_FOLDER}/data/44699"
  SHEEP_R3="${OUTPUT_FOLDER}/data/200000"
  CUP="${OUTPUT_FOLDER}/data/2592"
  ZEBRA="${OUTPUT_FOLDER}/data/54123"
  TRAIN="${OUTPUT_FOLDER}/data/135902"
  SCISSORS="${OUTPUT_FOLDER}/data/161008"

  BASE_OUTPUT="$(dirname "${OUTPUT_FOLDER}")/coco-experiment"

  SAMPLE_IMAGES="${BASE_OUTPUT}/sample-images"
  mkdir -p ${SAMPLE_IMAGES}

  cp -rT ${KITE} ${SAMPLE_IMAGES}/kite
  cp -rT ${MOTO} ${SAMPLE_IMAGES}/moto
  cp -rT ${GIRAFFE} ${SAMPLE_IMAGES}/giraffe

  TANGENT_PROFILE="${BASE_OUTPUT}/tangent-profile"
  mkdir -p ${TANGENT_PROFILE}

  cp -rT ${BASEBALL} ${TANGENT_PROFILE}/baseball

  PARAMETER_TUNNING="${BASE_OUTPUT}/parameter-tuning"
  mkdir -p ${PARAMETER_TUNNING}

  cp -rT ${SHEEP_R3} ${PARAMETER_TUNNING}/sheep_r3
  cp -rT ${SHEEP_R5} ${PARAMETER_TUNNING}/sheep_r5

  COMPLETION="${BASE_OUTPUT}/completion"
  mkdir -p ${COMPLETION}

  cp -rT ${CUP} ${COMPLETION}/cup
  cp -rT ${ZEBRA} ${COMPLETION}/zebra
  cp -rT ${TRAIN} ${COMPLETION}/train
  cp -rT ${SCISSORS} ${COMPLETION}/scissors

  cp ${OUTPUT_FOLDER}/data/box-plot-correction.png ${BASE_OUTPUT}/box-plot-correction.png
  cp ${OUTPUT_FOLDER}/data/box-plot-mixed.png ${BASE_OUTPUT}/box-plot-mixed.png
}


function clean(){
  rm -rf "${CONTOUR_CORRECTION_OUTPUT_DIR}/temp"
}


set -eo pipefail

restore_gc_object
run_contour_correction
extra_contour_correction
compute_metrics
correction_report
create_plots
create_report
running_time_table
copy_paper_figures

# clean
