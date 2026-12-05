%% ====== 基本参数 ======
clear all;clc;close all;
addpath (genpath('.\functions\Hadamard-single-pixel-imaging-main'))
addpath (genpath('.\functions\saveastiff-master\'))
filename = '.\ball\data\data_bin';      % 你的数据文件()名
channelCount = 2;                   % 双通道
bin=3;
round_num=1;
round_num_sim = 9;
npixels=64; 
T=6;

records_num_effective=2*npixels*npixels;
records_num=records_num_effective;
records_length=512;  % pre+post
method = 'fwht';

N=npixels*npixels;
dim = log2(npixels);
nStep=2;

nStep = 2;
% Get the order matrix
PathMat = zigzag(npixels);
nCoeft = npixels^2;

%% ====== 读取原始二进制 ======
data = zeros(records_length,channelCount*records_num);
cha = zeros(records_length,records_num, round_num);
chb = zeros(records_length,records_num, round_num);
chA = zeros(records_num_effective,round_num);
chB = zeros(records_num_effective,round_num);
target = zeros(npixels,npixels,3,3);
% target_result = zeros(npixels,npixels,round_num_sim);
b=zeros(npixels*bin,npixels*bin,round_num_sim);
for roi = 1:4
    for i = 1:round_num_sim
        i
        for m = 1:3
            for n = 1:3
                for j =1:round_num
                    filename_cat=[filename,num2str(bin),'_fwht_npixel',num2str(npixels),'_T',num2str(T),'_roi',num2str(roi),'_i',num2str(i),'_mn',num2str(m),num2str(n),'.bin'];
                    % filename_cat=[filename,num2str(bin),'_fwht_npixel',num2str(npixels),'_T',num2str(T),'_roi',num2str(roi),'_i',num2str(i),'_mn',num2str(m),num2str(n),'_j',num2str(j),'.bin'];
                    fprintf('%s\n',filename_cat);
                    fid = fopen(filename_cat, 'rb');
                    % fprintf(['round_',num2str(j),'\n']);
                    
                    if fid == -1
                        error('无法打开文件 %s', filename_cat);
                    end
                    raw = zeros(channelCount*records_length*records_num,1);
                    raw = fread(fid, 'uint16');  % 仍然按16bit读取
                    fclose(fid);
                    raw = bitshift(raw, -4);
                    
                    %% ====== 归一化、交错分离通道 ======
                    data = reshape(raw, records_length, []);
                    cha(:,1:records_num,j) = data(:,2:2:end);
                    chb(:,1:records_num,j) = data(:,1:2:end);
                    
                    %% ====== 利用 cha 对 chb 进行时间对齐 ======
                    [~,index] = max(cha(:,1:records_num,j),[],1);
                    ref_index = index(1);
                    
                    for ii = 1:records_num_effective
                        shift = ref_index - index(ii);
                        chb(:,ii,j) = circshift(chb(:,ii,j),shift);
                    end
                    
                    %% ====== 提取固定时间位置的光声幅值 ======
                    [~,peak_idx] = max(chb(:,1,1));
                    chB(:,j) = squeeze(chb(peak_idx,1:records_num,j));
                    
                    %% ====== 填充 IntensityMat ======
                    for iCoeft = 1:nCoeft
                        [iRow,jCol] = find(PathMat == iCoeft);
                        for iStep = 1:nStep
                            IntensityMat(iRow,jCol,iStep,j) = chB(2*(iCoeft-1)+iStep,j);
                        end
                    end
                end
                    %% 求解
                switch lower(method)
                    case 'fwht'
                        IntensityMat(:,:,:,j) = mean(IntensityMat,4);
                        fprintf('Using FWHT reconstruction...\n');
                        [target(:,:,m,n,i), spec] = getHSPIReconstruction( IntensityMat(:,:,:,end), nStep );
                        target(:,:,m,n,i) = target(:,:,m,n,i)*chA(1);
                    % case 'tval3'
                    %     fprintf('Using TVAL reconstruction...\n');
                    % 
                    %     opts.mu = 2^8;
                    %     opts.beta = 2^5;
                    %     opts.tol = 1E-3;
                    %     opts.maxit = 300;
                    %     opts.TVnorm = 1;
                    %     opts.disp = false;
                    %     opts.TVL2 = true;
                    %     [target(:,:,j), ~] = TVAL3(Ht, M(:,j), npixels, npixels, opts);
                    %     target = abs(target);
                    % otherwise
                    %     error('Unknown method: choose "fwht" or "tval".');
    
                end
                figure(2)
                subplot(9,round_num_sim,(n+3*(m-1)-1)*(round_num_sim)+i);
                target(target<0)=0;
                fprintf('\n====No. %d, mn = %d%d====\n', i, m,n)
                imagesc(target(:,:,m,n,i));title(sprintf('No. %d, mn = %d%d', i, m,n))
                % a(:,:,m,n,i)=target(:,:,m,n);
            end
        end
    
        for m=1:3
            for n=1:3
                b(m:3:end,n:3:end,i)=target(:,:,m,n,i);
                b(m:3:end,n:3:end,i)=target(:,:,m,n,i);
                b(m:3:end,n:3:end,i)=target(:,:,m,n,i);
            end
        end
        figure(3)
        subplot(3,3,i)
        imagesc(b(:,:,i))
    end
    savefile=strcat('.\ball\sub\orig\roi_',num2str(roi),'.tif');
    options.overwrite = false;
    saveastiff(b(:,:,:),savefile,options);
end

