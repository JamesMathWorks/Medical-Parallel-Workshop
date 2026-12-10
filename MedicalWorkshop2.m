%[text] ## Blocked Image Processing
%[text] ### Downloading Data
%[text] 우선은 큰 영상을 하나 다운로드해서 가져와 보겠습니다. 
zipFile = matlab.internal.examples.downloadSupportFile( ...
    "image","data/camelyon17/tumor_091.zip");
filepath = fileparts(zipFile);
unzip(zipFile,filepath)

fileName = fullfile(filepath,"tumor_091.tif");
%%
%[text] ### Creating Blocked Images
%[text] Pyramidal TIFF, multi-resolution pyramid 생성.
%load big microscopic image
bim = blockedImage(fileName);
%[text] 영상을 그럼 조금 살펴볼까요? 사이즈는 xx이고, 몇 by 몇 이네요. 
%imageshow(bim)
%bim.Size
%[text] 총 8개의 resolution이 있는걸 확인 할 수 있는데요, 이런걸 multi-resolution pyramid라고 하고, WSI나 대용량 의료 영상에 이런식으로 저장하는 경우가 많죠.
%[text] 눈썰미가 좋으신 분들은 이게 scale이나 위치가 맞지 않는다는 걸 아실겁니다. 확대/축소를 할때 끊기는 듯이 나타나는게 이때문입니다. [Blocked Image Spatial Referencing 예제](https://kr.mathworks.com/help/images/set-spatial-referencing-for-big-image.html)에선 이를 처리하는 과정을 보실 수 있습니다.
%[text] 저희는 이런 multi-resolution이 아니라, 고화질 하나만 있다고 가정하고 진행해 보겠습니다.
%extract level 3 fine resolution
%[text] 이를 띄어 보려 하면, 컴퓨터가 어려워 합니다.
%[text] zoomin zoomout 같은 ui가 잘 안됩니다. 너무 무겁기 때문이죠.
%figure(big microscopig image)
%[text] blockedImage를 사용하여 여러 level을 생성하고, 필요한 resolution만 불러 오겠습니다.
%create 3 step smaller resolution 
%blocked image (big microscopic image), level 1,2,3
%%
%[text] ### Applying Functions to Blocked Images
%[text] 시각화 말고도 컴퓨팅 자원이 많이드는 영상 데이터처리를 하고, 결과물을 볼수 있다는게 좋습니다.
%tic
%apply(bim,)
%toc
%%
%[text] ### Parallel Computing with Olaf
%[text] 아주 간단한 영상 처리인데도 시간이 많이 걸렸죠? 그렇기에 더 복잡한 변형을 하려면, 병렬처리가 필요합니다. AWS? olaf? Cluster에 연결하여 다시해 보겠습니다 (이건 추후 반영).
%tic
%apply(bim, parallel computing, more difficult processing)
%toc
%%
%[text] ### Deep learning 기초
%[text] 그럼 deep learning 한번 해 보겠습니다. 
%deepNetworkDesigner
%[text] 를 사용하면 손쉽게 모델을 생성할 수 있습니다.
%[text] 그럼 저희는 brain pixel segmentation을 해볼게요. 
%[text] 우선 사전 학습된 unet 모델을 가져와 보겠습니다.
%[text] unet 모델은 다음과 같은 방식으로 되어 있으며, input size가 달라도 재학습 없이 추론 가능하다는 장점이 있지요.
%deepNetworkDesigner를 사용한 input/output size 변경
%재현성을 위해 코드화도 진행
%[text] 하지만 pixel간의 간격, scale, 대상 이런게 다르면 전이학습을 해야하죠.
%추론 결과
%[text] 성능이 좋지 않은걸 볼 수 있습니다.
%[text] 그러면 새로운 류의 데이터에 학습도 한번 해 보겠습니다.
%[text] 다만 다운로드에 시간이 많이 걸리니까, 이건 저만 진행하겠습니다.
%학습 데이터 준비(다른 코드 파일에서).
%tic
% 그냥 학습 진행
%toc
%[text] 오래 걸리죠?
%tic
%병렬처리 아주 간단하게 가능합니다. 
%toc
%%
%[text] ### Python 연동
%[text] 그럼 마지막으로 python 코드 실행을 해보겠습니다. 간단한 Python 기능을 MATLAB에서 사용해 보고 싶을때 해볼 수 있습니다.
%pyenv를 통해 어떤 python 환경을 사용할지 정할 수 있습니다.
%[text] 그리고 삽입 작업 python code 실행으로 아주 간단히 python 코드 MATLAB에서 실행해 볼 수 있죠
%python code 실행
%[text] 반대로 MATLAB code도 Python에서 실행 가능합니다.
%vscode에서 import matlab.engine
%eng = matlab.engine.start_matlab()혹은 열려 있으면 eng = matlab.engine.connect_matlab()
%eng.MATLAB_CODE로 실행 가능합니다.
%[text] 근데 이러면 메모리 전송, hardware 부하, 배포에서 문제 등이 있을 수 있다.
%[text] 특히 컴퓨터 자원이 중요한 deep learning에서는. 그래서 pytorch,onnx,tensorflow 모델 불러오기, 그리고 반대로 배포 기능을 지원한다.
%[text] Pytorch unet brain tumor segmenatation을 python에서 가져와서, 이를 MATLAB에서 실행해 보겠습니다.
%deepNetworkDesigner에서 가져오면 됩니다 (아니면 함수 사용)
%MATLAB은 input size를 명시하라 하기에, 이를 지정해 줍니다.
%[text] 결과 보면, MATLAB에서 잘 돌아 갑니다.

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"onright"}
%---
