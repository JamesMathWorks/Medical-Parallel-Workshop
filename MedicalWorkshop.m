%[text] # Handling Large Medical Data on Parallel Server with MATLAB
%[text] 이번 워크샵에서는 대용량 의료영상을 블록 단위로 읽고 처리한 뒤, MATLAB Parallel Server로 계산을 확장하는 흐름을 살펴봅니다. 각 함수의 역할과 함께 데이터가 어디에 저장되고, 어느 컴퓨터의 메모리와 연산 자원을 사용하는지 확인합니다.
%[text:tableOfContents]{"heading":"Table of Contents"}
%[text] ## Blocked Image Processing 
%[text] ### Downloading Data
%[text] 우선은 큰 영상을 하나 다운로드해서 가져와 보겠습니다. 다운로드한 영상은 림프절 조직을 촬영한 Whole Slide Image(WSI)입니다. 압축 파일은 약 521 MB이지만, 가장 높은 해상도의 RGB 영상을 전부 읽으면 약 9.9 GB의 메모리가 필요합니다. 다운로드와 압축 해제는 수업 전에 완료해 두겠습니다.
zipFile = matlab.internal.examples.downloadSupportFile( ...
    "image","data/camelyon17/tumor_091.zip");
filepath = fileparts(zipFile);
unzip(zipFile,filepath)

fileName = fullfile(filepath,"tumor_091.tif");
%%
%[text] ### Creating Blocked Images
%[text] 먼저 `blockedImage` 객체를 만들겠습니다. 파일 경로로 객체를 생성하면 영상 전체를 메모리에 올리지 않고, 파일의 해상도 단계와 블록 정보를 확인할 수 있습니다. 실제 픽셀 데이터는 필요한 블록을 읽을 때 가져옵니다.
bim = blockedImage(fileName);
bim.Size
%[text] 총 8개의 해상도가 이미 파일에 들어 있습니다. Level 1은 53,760 × 61,440 픽셀이고, 숫자가 커질수록 해상도가 낮아집니다. 같은 조직을 여러 크기로 저장한 구조를 다중 해상도 피라미드라고 합니다. 여기서는 기존 피라미드를 읽은 것이며, 아직 새 피라미드를 만든 것은 아닙니다.
imageshow(bim);
%[text] 전체 조직을 본 뒤 마우스 휠로 확대해 보겠습니다. imageshow는 현재 화면에 맞는 해상도를 선택합니다. 다만 이 파일은 해상도별로 같은 위치가 정확히 정렬되어 있지 않아, 해상도가 바뀔 때 조직의 위치나 모양이 어긋나 보일 수 있습니다. 이것은 표시 속도와 별개의 공간좌표 문제입니다. 자세한 보정 과정은 [Blocked Image Spatial Referencing 예제](https://kr.mathworks.com/help/images/set-spatial-referencing-for-big-image.html)에 있습니다.
%%
%[text] ### Displaying a Single-Resolution Image
%[text] 실습에서는 메모리 부담을 줄이기 위해 원본의 Level 3을 가져와 단일 해상도 영상처럼 사용하겠습니다. `gather(bim,Level=3)`는 선택한 레벨의 픽셀 배열 전체를 PC 메모리로 읽습니다. 가장 높은 해상도 전체를 읽지는 않지만, 선택한 레벨과 처리 중 생성되는 배열이 메모리에 들어가야 합니다.
tic;
singleLevelImage = gather(bim,Level=3);
%size(singleLevelImage)
imshow(singleLevelImage);
%title("Level 3을 일반 영상으로 표시");
toc;
%[text] 그림을 별도 창으로 열고 확대와 축소를 해보겠습니다. 일반 영상으로 표시하면 선택한 해상도의 픽셀 배열 전체를 메모리에 두고 사용합니다. 영상이 커질수록 읽기와 표시 부담이 커집니다.
%%
%[text] ### Creating a Three-Level Pyramid
%[text] 이 단일 해상도 영상으로 새 피라미드를 만들어 보겠습니다. 원래 크기, 가로와 세로가 각각 1/4인 크기, 각각 1/16인 크기의 세 단계를 만들고, 512 × 512 픽셀 블록으로 나눕니다.
bimSingle = blockedImage(singleLevelImage,BlockSize=[512 512]);
bimSmall = makeMultiLevel2D(bimSingle,Scales=[1 1/4 1/16], ...
    BlockSize=[512 512]);
imageshow(bimSmall);
%[text] 다시 전체 조직을 보고 확대해 보겠습니다. 이번에는 하나의 영상에서 각 해상도를 만들었기 때문에 동일한 위치를 일관되게 탐색할 수 있습니다. 전체를 볼 때는 작은 영상을 사용하고, 확대할 때는 필요한 해상도와 블록을 선택해서 표시합니다.
%[text] 피라미드 생성에는 추가 처리 시간과 저장 공간이 필요합니다. 이번 `bimSingle`과 `bimSmall`은 메모리에 있는 영상을 기반으로 만듭니다. 실제 대용량 작업에서는 파일 기반 `blockedImage`를 사용하고, `makeMultiLevel2D`나 `apply`의 `OutputLocation`을 지정해 결과도 디스크에 저장할 수 있습니다.
%%
%[text] ### Applying Functions to Blocked Images
%[text] `apply`는 각 블록에 지정한 함수를 적용합니다. 아래에서는 기본 처리 레벨인 Level 1을 사용하며, `bs.Data`가 해당 블록의 픽셀 배열입니다. `im2gray`로 회색조로 바꾸고 `edge`의 Canny 방식으로 경계를 검출합니다. `[]`는 자동 임계값, 마지막 `2`는 가우시안 필터의 표준편차입니다.
%[text] 블록을 처리하는 함수는 두 가지 방식으로 만들 수 있습니다. 첫 번째는 골뱅이와 입력 변수로 시작하는 익명 함수입니다. 이때 processBlock이라는 변수에 함수 핸들이 저장되기 때문에, apply에 그대로 넘기면 됩니다.
%[text] 두 번째는 function으로 시작하는 이름 있는 함수입니다. 이 경우에는 함수 이름 앞에 골뱅이를 붙여 함수 핸들을 만든 다음, apply에 넘깁니다. 두 방식 모두 블록 하나를 받아 같은 경계 검출을 수행합니다.
%[text] `tic`과 `toc`으로 처리 시간을 측정합니다. 
processBlock = @(bs) edge(im2gray(bs.Data),"Canny",[],2);
% function Y = processBlock(bs)
%     Y = edge(im2gray(bs.Data),"Canny",[],2);
% end


tic;
bimProcessed = apply(bimSmall,processBlock);
%bimProcessed = apply(bimSmall,@processBlock);

toc;
%%
%[text] #### Using Apply with GPU (if GPU available)
%[text] 이번에는 GPU를 사용해 블록을 처리해 보겠습니다.
%[text] GPU를 사용하려면 `gpuArray`로 이미지 데이터를 CPU 메모리에서 GPU 메모리로 전송해야 합니다. 이후 GPU에서 Sobel 방식으로 경계를 검출하고, `gather`를 사용해 처리 결과를 다시 CPU 메모리로 가져옵니다. 여기서는 GPU에서 지원되는 Sobel 방식을 사용합니다. `UseParallel=true`는 여러 블록을 병렬 워커에서 처리하도록 설정하는 옵션이며, GPU 내부의 병렬 연산과는 구분됩니다. 다만 GPU를 사용하거나 병렬 처리를 한다고 항상 빨라지는 것은 아닙니다. GPU와 CPU 사이의 데이터 전송, 병렬 워커에 작업을 분배하는 과정에서도 시간이 소요되기 때문입니다. 특히 이미지가 작거나 블록별 연산량이 적으면 이러한 추가 비용 때문에 오히려 CPU에서 순차적으로 처리하는 것보다 느려질 수도 있습니다.
% GPU require gatehr and gpuArray
processBlockGPU = @(bs) gather(edge(gpuArray(im2gray(bs.Data)), "Sobel")); %for using GPU
% Single-GPU
tic;
bimProcessed = apply(bimSmall,processBlockGPU); 
toc;
% Multi-GPU
tic;
bimProcessed = apply(bimSmall,processBlockGPU,UseParallel=true,OutputLocation=tempname('./'));
toc;
%%
%[text] ### Parallel Computing on Larger Image
%[text] 세 가지 방식은 데이터 위치와 PC의 메모리 여유에 따라 선택하는 방법입니다. Option 1은 PC에 전체 블록을 준비해 전송하고, Option 2는 PC에서 배치 단위로 읽어 전송하며, Option 3은 서버에 둔 데이터를 서버에서 읽고 처리합니다. 번호가 커질수록 항상 빨라지는 것은 아닙니다.
%[text] Option 1과 2는 AWS의 대화형 pool에 연결한 뒤 각 섹션을 실행합니다. `parfor`는 현재 pool을 사용하므로 실행 전에 선택한 클러스터 프로파일과 pool을 확인합니다. Option 3은 기존 pool을 종료하고 `batch` 작업 안에 별도의 pool을 만듭니다. 클라이언트의 Parallel Computing Toolbox와 서버의 MATLAB Parallel Server, 데이터 경로와 접근 권한은 실습 전에 준비합니다.
%[text] 현재 코드는 경계 여백, 입력 읽기, 출력 저장 및 작업 시작 비용이 서로 다릅니다. 저장된 실행 시간은 참고값이며, 속도를 비교할 때는 처리 조건과 측정 구간을 맞추고 파일 업로드·다운로드 시간도 따로 확인합니다.
%%
%[text] #### Option 1. PC에 전체 블록을 준비하고 parfor로 전송
%[text] PC에서 `getBlock`으로 `bimSmall`의 블록을 추출해 셀 배열에 준비합니다. `parfor`는 독립적인 블록 계산을 워커에 분배하고 결과를 PC로 돌려줍니다. 별도의 SFTP 업로드 절차는 없지만, 입력 픽셀 배열과 계산 결과는 네트워크로 전송됩니다.
%[text] 기존 배열 기반 코드를 서버에서 실행하는 원리를 보기 좋은 방식입니다. 다만 모든 입력 블록과 반환 결과가 PC 메모리에 들어가야 하며, 데이터 준비와 네트워크 전송 시간이 전체 성능에 영향을 줍니다.
tic;
blocks = cell(27,30);
BW = cell(27,30);
for r = 1:27 %27
    for c = 1:30 %30
        blocks{r,c} = getBlock(bimSmall,[r c 1]); %메모리에 로드
    end
end
parfor k = 1:810 %810
    BW{k} = edge(im2gray(blocks{k}),"Canny",[],2);
end
toc;
%[text] 저장된 출력에서는 약 120초가 걸렸지만, 실제 시간은 pool과 네트워크 상태에 따라 달라집니다. 현재 코드는 이 영상에 맞춘 27 × 30, 총 810개 블록을 처리합니다. `cell2mat`은 반환된 블록을 하나의 결과 배열로 합칩니다.
bimProcessed2 = blockedImage(cell2mat(BW),BlockSize=[512 512]);
imageshow(bimProcessed2);
%[text] 이 방식은 전체 입력 블록을 PC에 준비할 수 있을 때 사용할 수 있습니다. 입력 전체를 메모리에 두기 어렵다면, 다음 Option 2처럼 조금씩 읽어 보내거나 Option 3처럼 데이터를 서버에 두는 방식을 고려합니다.
%%
%[text] #### Option 2. apply로 배치 단위로 읽고 parfor로 전송
%[text] `apply`가 PC에서 원본 파일의 Level 3을 읽고, `processBlock2` 안의 `parfor`가 계산을 워커에 분배합니다. `UseParallel=false`는 `apply` 자체의 병렬 실행만 끄는 설정이며, 내부 `parfor`는 현재 pool을 사용합니다.
%[text] `BlockSize=[512 512]`는 블록의 공간 크기이고, `BatchSize=32`는 함수에 한 번에 전달할 최대 블록 수입니다. 워커 수를 뜻하지 않습니다. 첫 호출에는 한 블록을 전달하고 마지막에는 32개보다 적게 전달할 수 있으므로, 함수에서는 실제 전달 개수인 `bs.BatchSize`를 사용합니다. `PadPartialBlocks=true`는 가장자리의 작은 블록도 같은 크기로 채워 배치로 묶기 위한 설정입니다.
%[text] RGB 블록 여러 개는 `X`의 네 번째 차원으로 전달되므로 `X(:,:,:,i)`로 한 블록씩 꺼냅니다. 이 방식은 입력을 배치별로 읽지만, 현재 호출의 출력은 PC 메모리에 쌓입니다. 배치마다 전송과 완료 대기가 발생하므로 블록 수, 연산량, 네트워크 상태에 따라 성능이 달라집니다.
tic;
result = apply(bimSmall,@processBlock2,Level=3, ...
    BlockSize=[512, 512], ...
    BatchSize=32, ...
    PadPartialBlocks=true, ...
    UseParallel=false);
toc;
imageshow(result);

function Y = processBlock2(bs)
    X = bs.Data;
    parfor i = 1:bs.BatchSize
        Y(:,:,i) = edge(im2gray(X(:,:,:,i)),"Canny",[],2); %여러 batch i를 parfor에서 처리하기에, 함수의 형태가 조금 다릅니다.
    end
end
%%
%[text] #### Option 3. 서버 파일 시스템에 업로드 후 병렬 처리 및 결과 다운로드
%[text] 입력 파일을 서버에 준비하고, 서버에서 블록을 읽어 처리한 뒤 결과 파일을 가져옵니다. 같은 데이터를 반복 처리하거나 PC에서 계속 블록을 전송하는 비용이 클 때 유용합니다. 최초 업로드 시간과 결과 다운로드 시간은 계산 시간과 별도로 고려합니다.
%[text] 서버에 파일이 있다는 것만으로 모든 워커가 읽을 수 있는 것은 아닙니다. 작업을 실행하는 워커와 pool의 모든 워커가 입력 파일과 출력 폴더에 접근할 수 있는 공유 경로를 사용해야 합니다.
%[text] #### Accessing Cloud Data
%[text] 서버 파일에 접근하려면 서버 주소, 계정, PEM 파일 경로가 필요합니다. 아래는 이 실습의 AWS 환경을 위한 SFTP 접속 예시이며, 접속 정보는 사용 환경에 맞게 준비합니다. `cd(s,...)`는 SFTP 연결의 원격 폴더를 선택하고, `dir(s,...)`는 원격 파일 목록을 확인합니다. SFTP는 파일 전송 연결이며, PC에 공유 디스크를 마운트하거나 MATLAB의 parallel pool을 연결하는 기능은 아닙니다.
pemFile = "C:\Users\jpark\OneDrive - MathWorks\Desktop\261217_IBS_ParallelMedicalAgenticWorkshop\AWSParallelKey\workshop.pem";
s = sftp("52.193.55.108","clouduser",PrivateKeyFile=pemFile);
cd(s,"/");
dir(s);
%[text] #### Uploading File to server
%[text] `/shared/persisted`는 서버의 절대 경로입니다. SFTP로 접속하는 계정의 쓰기 권한과 MATLAB 워커의 읽기·쓰기 권한을 사전에 확인합니다. `localFile`은 PC에 미리 준비한 `bimSmall.tif`를 가리킵니다. 앞에서 메모리에 만든 `bimSmall` 객체가 이 파일로 자동 저장되는 것은 아닙니다.
%[text] `mput`은 PC 파일을 서버로 업로드하는 함수입니다. 현재 업로드 줄은 주석 처리되어 있으므로, 이 예제는 입력 파일이 서버에 미리 준비되어 있다는 전제로 진행합니다. `dir(s,remoteFolder)`로 서버 폴더의 내용을 확인합니다.
remoteFolder = "/shared/persisted";
localFile = fullfile(pwd, "bimSmall.tif");

% 파일 업로드
%uploadedFiles = mput(s, localFile, remoteFolder);

% 서버 폴더 확인
dir(s, remoteFolder)
%%
%[text] #### Cluster에 batch 할당하기
%[text] `parcluster`는 저장된 클러스터 프로파일의 설정을 가져옵니다. 아래의 "MATLAB Parallel Server"는 이 실습에서 사용하는 프로파일 이름입니다. `batch`는 서버에 함수를 제출하며, 입력 인수와 필요한 코드가 작업에 전달됩니다. `Pool=3`은 병렬 계산용 워커 3개를 요청하며, 함수를 실행하는 워커 1개를 더해 총 4개의 워커가 필요합니다.
%[text] 아래 그림은 기존 대화형 pool을 종료한 뒤 새 batch 작업을 실행하는 흐름입니다. `delete(gcp("nocreate"))`는 현재 연결된 pool을 종료하며, 그 pool은 로컬 또는 원격 클러스터에 있을 수 있습니다.
%[text] AWS Cluster (전체 컴퓨팅 자원)
%[text] │
%[text] ├── 기존 대화형 Pool (워커 4개, batch 제출 전에 종료)
%[text] │   ├── Worker 1
%[text] │   ├── Worker 2
%[text] │   ├── Worker 3
%[text] │   └── Worker 4
%[text] │
%[text] └── 새 Job (batch로 제출한 작업, 총 워커 4개)
%[text]     ├── Worker 1 (작업 실행)
%[text]     └── Pool (병렬 처리용 워커 3개)
%[text]         ├── Worker 2
%[text]         ├── Worker 3
%[text]         └── Worker 4
%[text] `CurrentFolder="."`는 워커의 시작 폴더를 그대로 사용하도록 합니다. `batch` 제출 후에는 MATLAB에서 다른 일을 할 수 있지만, 여기서는 `wait(j)`로 완료를 기다립니다. `diary(j)`로 서버 실행 로그를 확인하고, `fetchOutputs(j)`로 함수 반환값을 셀 배열로 가져옵니다.
delete(gcp("nocreate")) %우선은 병렬처리 local PC에서의 pool 접근을 끕니다

tic;
c = parcluster("MATLAB Parallel Server");

j = batch(c, @processAWS, 1, {}, ...
    Pool=3, CurrentFolder=".");

wait(j); %j가 마칠때까지 대기

% AWS 실행 로그
diary(j)

% 결과 저장 경로
result = fetchOutputs(j);
disp(result{1})
toc;
%[text] 서버에서 실행하는 `processAWS` 함수입니다. 파일 기반 `blockedImage`를 만들고, `apply`의 `UseParallel="on"`으로 작업 내부의 pool을 사용합니다.
%[text] `tempname`은 새로운 출력 경로 이름을 만들고, `apply`가 `OutputLocation`에 결과 블록을 저장합니다. 여기서는 `BorderSize=[8 8]`로 주변 8픽셀을 포함해 계산합니다. 반환되는 `bimProcessed`는 서버에 저장된 결과를 참조하는 `blockedImage` 객체입니다.
function bimProcessed = processAWS()

bim = blockedImage("/shared/persisted/bimSmall.tif");
processBlock = @(bs) edge(im2gray(bs.Data),"Canny",[],2);

outDir = tempname("/shared/persisted");

bimProcessed = apply(bim, processBlock, ...
    Level=1, ...
    BlockSize=[512 512], ...
    BorderSize=[8 8], ...
    UseParallel="on", ...
    OutputLocation=outDir);

end
%%
%[text] #### Downloading a Server File (완료 후 실행)
%[text] `fetchOutputs`는 함수 반환값을 가져오며, 디스크 기반 `blockedImage`가 참조하는 영상 폴더까지 자동으로 다운로드하지는 않습니다. 서버 경로에 접근할 수 없는 PC에서는 객체를 불러올 때 경로 관련 경고가 나타날 수 있습니다. 결과 파일을 PC로 가져온 뒤 로컬 경로로 `blockedImage`를 열어야 합니다.
%[text] `mget`은 서버 파일이나 폴더를 PC로 다운로드하는 함수입니다. 아래 다운로드 줄은 주석 처리되어 있고, 고정된 폴더 경로와 시각화는 미리 준비한 결과를 사용합니다. 새 작업은 매번 다른 `outDir`에 저장되므로, 실제 다운로드 및 시각화 대상은 그 작업의 출력 경로와 연결되어야 합니다. `close(s)`는 SFTP 연결을 종료합니다.
remotePath = remoteFolder + "/tp7217b32e_05a8_4ea5_9c86_4faf2738f2ca";
tic;
% AWS → 로컬 다운로드
%downloadedFiles = mget(s, remotePath, pwd);
toc;
% SFTP 연결 종료
close(s);
% Visualization
imageshow(blockedImage("C:\Users\jpark\OneDrive - MathWorks\Desktop\261217_IBS_ParallelMedicalAgenticWorkshop\MedicalWorkshop\Medical-Parallel-Workshop\shared\persisted\tp7217b32e_05a8_4ea5_9c86_4faf2738f2ca"));
%%
%[text] ### Option4. 공유 폴더를 사용할 수 있는 경우: `apply`로 병렬 처리하기
%[text] PC와 Parallel Server 워커가 **같은 파일을 각자의 경로에서 열 수 있다면**(Samba 등을 통해), PC MATLAB에서 `apply`를 호출해 AWS 워커에서 블록을 병렬 처리할 수 있습니다. 별도의 `batch`나 `parfor`는 필요하지 않습니다.
%[text] 예를 들어, 같은 공유 폴더가 Windows PC에서는 `Z:\workshop`, AWS 워커에서는 `/shared/persisted`로 보인다고 가정합니다. `AlternateFileSystemRoots`에 두 경로를 지정하면 MATLAB이 입력과 출력에 대응하는 경로를 사용합니다. 이 옵션은 경로를 매핑할 뿐, 공유 폴더를 만들거나 파일을 전송하지는 않습니다.
% R2026b 기준. AWS 풀이 아직 열려 있지 않을 때만 실행합니다.
parpool("MATLAB Parallel Server");

pcRoot  = "Z:\workshop";      % Windows에서 연결한 공유 폴더
awsRoot = "/shared/persisted"; % AWS 워커에서 보이는 같은 폴더

bim = blockedImage(fullfile(pcRoot,"bimSmall.tif"), ...
    AlternateFileSystemRoots=[pcRoot, awsRoot]);

processBlock = @(bs) edge(im2gray(bs.Data),"Canny",[],2);

result = apply(bim,processBlock, ...
    UseParallel="on",OutputLocation=tempname(pcRoot));

imageshow(result);
%%
%[text] ### Masking Unnecessary Blocks with Annotations
%[text] `bimSmall` 위에 그린 다각형 annotation을 workspace의 `annotation` 변수로 준비해 두겠습니다. `createMask(annotation)`으로 이진 마스크를 만들고, `selectBlockLocations`로 마스크와 겹치는 블록을 선택합니다. 마스크는 처리할 영상과 같은 위치를 나타내도록 좌표와 해상도를 맞춰야 합니다.
%[text] `InclusionThreshold=0`은 마스크가 한 픽셀이라도 포함된 블록을 선택한다는 뜻입니다. 선택 결과인 `bls`를 `apply`의 `BlockLocationSet`에 전달하면 해당 블록에만 함수를 적용합니다. [마스크를 통한 효율적 블록 처리 예제](https://kr.mathworks.com/help/images/process-big-image-efficiently-using-mask.html).
%imageshow(bimSmall);

mask = createMask(annotation);
bls = selectBlockLocations(bimSmall,Masks=blockedImage(mask),InclusionThreshold=0);
tic;
bimMasked = apply(bimSmall,processBlock,BlockLocationSet=bls,BorderSize=[8 8]);
toc;
imageshow(bimMasked);
%[text] 선택된 블록은 ROI 바깥의 픽셀까지 함께 처리하며, 처리하지 않은 블록은 이 이진 결과에서 0으로 표시됩니다. ROI 경계에 맞춰 픽셀 단위로 잘라내는 연산은 아닙니다. 의미 있는 영역의 블록만 선택하면 처리량을 줄일 수 있습니다.
%[text] 실제 시간 차이는 ROI 크기와 연산량에 따라 달라집니다. 앞선 전체 블록 처리에는 여백이 없고 이 호출에는 `BorderSize=[8 8]`이 있으므로, 엄밀한 성능 비교를 하려면 경계 여백 등 나머지 조건도 같아야 합니다.
%%
%[text] ### Applying Pre-trained Deep Learning Models to Blocked Images
%[text] 추가 예제로 블록별 사전 학습 모델 적용을 살펴봅니다. 아래 주석 코드는 `imsegsam`에 작은 `sam2-tiny` 모델과 `PointGridSize=[32 32]`를 지정합니다. 이는 가로·세로 32개씩, 총 1,024개의 탐색점을 사용한다는 뜻입니다. `labelmatrix`는 분할 결과를 객체 번호 영상으로 바꿉니다. 객체 번호는 각 블록 안에서만 유효하며, 블록 경계를 가로지르는 객체는 서로 다른 객체로 분할될 수 있습니다.
%[text] 실행에는 Deep Learning Toolbox와 **Image Processing Toolbox Model for Segment Anything Model 2** 지원 패키지가 필요합니다. `imsegsam`의 기본 `ExecutionEnvironment="auto"`는 지원 GPU와 Parallel Computing Toolbox를 사용할 수 있으면 GPU를, 그렇지 않으면 CPU를 사용합니다. 입력을 직접 `gpuArray`로 바꿀 필요는 없습니다. 서버에서는 함수를 실행하는 워커가 접근할 수 있는 GPU를 사용합니다.
%[text] 현재 `bls`는 `bimSmall`에서 선택한 블록이고, 아래 주석 코드의 적용 대상은 원본 `bim`입니다. 실행 예제로 사용할 때는 블록 선택에 사용한 영상과 실제 적용할 영상의 해상도·좌표를 일치시켜야 합니다.
% samBlock = @(bs) uint16(labelmatrix(imsegsam(bs.Data, ...
%     ModelName="sam2-tiny",PointGridSize=[32 32],Verbose=false)));
% tic;
% bimSAM = apply(bim,samBlock,BlockLocationSet=bls);
% toc;
% imageshow(bim,OverlayData=bimSAM);
%[text] ### Applying Functions to Blocked Images with GPU
%[text] 일반 영상 처리 함수의 GPU 사용 방식도 살펴보겠습니다. `gpuArray`는 블록 데이터를 GPU 메모리로 옮기고, `gather`는 계산 결과를 CPU 메모리로 가져옵니다. 아래 `edge`의 Sobel 방식은 GPU 배열을 지원합니다. Canny와 approxcanny 방식은 GPU 배열을 지원하지 않으며, Canny에서 사용한 표준편차 인수도 Sobel에는 적용하지 않습니다.
%[text] `UseParallel`은 여러 워커에 작업을 분배하는 설정이고, GPU 사용 자체에 필수인 옵션은 아닙니다. 병렬 실행 시에는 함수를 실행하는 각 워커의 GPU 접근과 출력 경로 접근을 확인해야 합니다. 여러 워커가 하나의 GPU를 공유하면 메모리와 연산 자원을 경쟁할 수 있습니다.
%[text] 현재 호출의 `BatchSize=32`에는 추가 제약이 있습니다. `apply`의 배치 크기가 1보다 크면 `PadPartialBlocks=true`가 필요하며, 처리 함수도 마지막 차원에 묶여 들어오는 여러 블록을 다룰 수 있어야 합니다. 아래 익명 함수는 RGB 블록 하나를 처리하는 형태이므로 현재 호출 설정 그대로는 맞지 않습니다. 단일 블록 예제에는 기본 `BatchSize=1`이 맞고, 여러 블록을 묶으려면 배치 대응 함수가 필요합니다.
%[text] 작은 블록에서는 GPU 전송 비용이 계산 시간보다 클 수 있습니다. CPU와 GPU의 속도를 비교할 때는 양쪽의 알고리즘을 Sobel로 통일하고 블록 크기와 입출력 조건도 맞춰야 합니다. 앞선 CPU의 Canny 결과와 이 GPU의 Sobel 결과는 알고리즘 자체가 다릅니다.
processBlockGPU = @(bs) gather(edge(im2gray(gpuArray(bs.Data)),"sobel"));

tic;
bimProcessedGPU = apply(bimSmall, ...
    processBlockGPU, ...
    useParallel="on", ...
    BatchSize=32, ...
    OutputLocation="./Result");
toc;
imageshow(bimProcessedGPU);
%%
%[text] ## 
%[text] ## 
%[text] ## 
%[text] ## 
%[text] ## 
%[text] ## 
%%
%[text] ## Python 연동 및 Deep Learning 기초
%[text] 선택 확장으로 MATLAB에서 Python 함수를 호출하고, 사전 학습 모델을 MATLAB으로 가져오는 흐름을 살펴봅니다. Python 환경과 필요한 패키지는 실습 전에 준비합니다. [MATLAB에서 직접 Python 기능 호출 예제](https://kr.mathworks.com/help/matlab/matlab_external/ways-to-call-python-from-matlab.html).
%pyenv
%[text] Python 모듈이나 함수 앞에 `py.`를 붙이면 MATLAB에서 직접 호출할 수 있습니다. 아래는 Python의 문자열 객체를 만드는 간단한 예입니다.
pythonResult = py.str('hello');
%[text] 여러 줄의 Python 코드는 Live Editor의 Python 코드 실행 작업이나 `pyrun`으로 실행할 수 있습니다. 아래에서는 지정한 Python 변수 `model`과 `X`를 MATLAB 변수 `model`과 `X2`로 가져옵니다.
%[text] 딥러닝에서는 Python 모델을 직접 호출하거나, 지원되는 모델을 MATLAB 네트워크로 변환해 사용할 수 있습니다. 직접 호출할 때는 Python 환경과 데이터 변환 비용을 함께 관리해야 합니다. 모델을 가져오면 이후 MATLAB의 추론 함수로 실행할 수 있지만, 지원 연산과 입력 형식·전처리를 확인해야 합니다. [Pytorch Brain Segmentation Model](https://pytorch.org/hub/mateuszbuda_brain-segmentation-pytorch_unet/)
%[text] 아래 Python 코드는 사전 학습된 U-Net을 불러와 추론 모드로 설정하고, 1 × 3 × 256 × 256 형태의 예시 입력으로 TorchScript 파일을 저장합니다. 무작위 입력은 모델 내보내기에 사용하는 예시입니다.
%python code 실행
% Python code input %[task:571c]
pycode = [...
"import torch",...
"model = torch.hub.load('mateuszbuda/brain-segmentation-pytorch', 'unet',",...
"    in_channels=3, out_channels=1, init_features=32, pretrained=True, trust_repo=True)",...
"",...
"",...
"model.eval()",...
"X = torch.randn(1, 3, 256, 256)",...
"torch.jit.trace(model.cpu(), X).save(""brain_unet.pt"")"...
];

try
    [model, X2] = pyrun(pycode, ...
         [ "model" "X" ])
catch ME2
    % Clear temporary variables from workspace and from Python
    clear pycode;
    rethrow(ME2)
end

% Clear temporary variables from workspace and from Python
clear pycode; %[task:571c]
%[text] `importNetworkFromPyTorch`는 PyTorch 모델을 MATLAB 네트워크로 가져오는 함수이며, **Deep Learning Toolbox Converter for PyTorch Models**가 필요합니다. 시간상 현재 가져오기 줄은 주석 처리되어 있고, 대신 미리 준비한 `brain_unet.mat`의 `net`을 불러옵니다.
%[text] `deepNetworkDesigner`에서 네트워크를 확인합니다. 입력층이 없는 경우에는 크기 256 × 256 × 3의 입력층과 모델에 맞는 정규화 설정을 준비해야 합니다. deepNetworkDesigner(net)을 통해 입력층이 추가된 초기화된 네트워크를 net\_1으로 workspace로 내보냅니다.
%net = importNetworkFromPyTorch("brain_unet.pt");
load("brain_unet.mat");
deepNetworkDesigner(net); %add Input layer (256,256,3)
%%
%[text] ### 데이터에 적용해보기
%[text] `niftiread`로 NIfTI 볼륨 전체를 메모리에 읽고 가운데 슬라이스를 선택합니다. `repmat`은 같은 슬라이스를 3채널로 복제하고, `dlarray(X,"SSCB")`는 공간 두 차원·채널·배치의 의미를 표시합니다. `predict`로 추론한 뒤 0.5를 기준으로 이진 마스크를 만듭니다.
%[text] 이 모델은 뇌 MRI의 FLAIR 이상 영역 분할을 위해 학습되었습니다. 같은 슬라이스를 3채널로 복제하는 것만으로 학습 데이터의 입력 조건과 전처리가 재현되지는 않습니다. 여기서는 모델 호출과 결과 표시를 살펴보며, 분할 성능을 평가하려면 입력 영상의 적합성, 학습 당시 전처리, 정답 마스크를 별도로 확인해야 합니다.
vol = niftiread("HC_001_procimg.nii");
size(vol)
% 가운데 슬라이스 표시
img = vol(:,:,64);
imshow(img,[]);
% 3채널 입력
X = repmat(double(img),1,1,3);
Y = predict(net_1,dlarray(X,"SSCB"));
% 이진 분할
mask = extractdata(Y(:,:,1,1)) > 0.5;

% 결과 확인
figure
imshowpair(img,mask,"montage")
%%
%[text] 반대로 Python에서는 MATLAB Engine API를 통해 MATLAB 함수를 호출할 수 있습니다. MATLAB을 새로 시작하거나 공유된 MATLAB 세션에 연결한 뒤, 엔진 객체를 통해 함수를 실행합니다. [Python에서 MATLAB 함수 호출하기 예제](https://kr.mathworks.com/help/matlab/matlab_external/call-matlab-functions-from-python.html)
%vscode에서 import matlab.engine
%eng = matlab.engine.start_matlab()혹은 열려 있으면 eng = matlab.engine.connect_matlab()
%eng.MATLAB_CODE로 실행 가능합니다.

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"inline","rightPanelPercent":41.5}
%---
%[task:571c]
%   data: {"appState":"{\"PyInputModeCodeRadioBtn\":{\"Value\":true},\"PyInputModeFileRadioBtn\":{\"Value\":false},\"InputCode\":{\"Value\":[\"import torch\",\"model = torch.hub.load('mateuszbuda\/brain-segmentation-pytorch', 'unet',\",\"    in_channels=3, out_channels=1, init_features=32, pretrained=True, trust_repo=True)\",\"\",\"\",\"model.eval()\",\"X = torch.randn(1, 3, 256, 256)\",\"torch.jit.trace(model.cpu(), X).save(\\\"brain_unet.pt\\\")\"]},\"InputFile\":{\"Value\":\"\"},\"InputFileName\":\"\",\"OutputOptionsPanel\":{\"Collapsed\":true},\"OutputOptionsAllRadioBtn\":{\"Value\":true},\"OutputOptionsSelectRadioBtn\":{\"Value\":false},\"OutputOptionsGrid\":{\"RowHeight\":[30,0,30]},\"OutputOptionsSelectGrid\":{\"RowHeight\":[0,\"1x\",\"1x\",\"1x\"],\"Visible\":\"off\"},\"LargeOutputVarSizeDetected\":false,\"ForceSelectVars\":true,\"OutputOptionsOutputsListBox\":{\"Items\":[],\"Value\":[]},\"OutputOptionsSelectListBox\":{\"Items\":[\"model\",\"X\"],\"Value\":[]},\"DisplayOutputCheckBox\":{\"Value\":true},\"codestr\":\"import torch\\nmodel = torch.hub.load('mateuszbuda\/brain-segmentation-pytorch', 'unet',\\n    in_channels=3, out_channels=1, init_features=32, pretrained=True, trust_repo=True)\\n\\n\\nmodel.eval()\\nX = torch.randn(1, 3, 256, 256)\\ntorch.jit.trace(model.cpu(), X).save(\\\"brain_unet.pt\\\")\",\"mlvars\":[],\"pyvars\":[\"model\",\"X\"]}","autorun":"0","collapsed":"0","outputs":"model,X","run":"section","taskClassDefFile":"python.internal.task.RunPythonCodeTask","uniqueId":"matlab\/RunPythonCode","variablesMap":"{\"ME\":\"ME2\",\"X\":\"X2\",\"model\":\"model\",\"pycode\":\"pycode\"}","view":"controls-and-code"}
%---
