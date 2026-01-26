FROM quay.io/jupyter/base-notebook

USER root

# Env
# ---
ENV LIB=/usr/local/lib \
    ARCH="x86_64-linux-gnu"

# System packages
# ---------------
RUN apt-get update --fix-missing > /dev/null \
    && apt-get install -y build-essential ca-certificates subversion wget git vim bash liburi-perl \
                          libopenmpi-dev openmpi-bin libnetcdff-dev libnetcdf-dev \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*


# HDF5
# ----
RUN cd ${LIB} && \
    wget -O hdf5.tar.gz https://support.hdfgroup.org/releases/hdf5/v1_14/v1_14_5/downloads/hdf5-1.14.5.tar.gz && \
    tar -xvf hdf5.tar.gz && \
    cd hdf5-1.14.5 && \
    ./configure --enable-fortran --enable-parallel --enable-hl --enable-shared --prefix=/usr/lib/${ARCH}/ && \
    make -j"$(nproc)" && make install


# netcdf-c
# --------
RUN cd ${LIB} && \
    wget -O netcdf-c.tar.gz https://github.com/Unidata/netcdf-c/archive/refs/tags/v4.7.3.tar.gz && \
    tar -xvf netcdf-c.tar.gz && \
    cd netcdf-c-4.7.3 && \
    export CPPFLAGS=-I/usr/lib/${ARCH}/include && \
    export LDFLAGS="-Wl,-rpath,/usr/lib/${ARCH}/lib -L/usr/lib/${ARCH}/lib -lhdf5_hl -lhdf5" && \
    export CC=mpicc && \
    ./configure --enable-parallel-tests --enable-netcdf-4 --enable-shared --prefix=/usr/lib/${ARCH}/ && \
    make -j"$(nproc)" && make install


# netcdf-fortran
# --------------
RUN cd ${LIB} && \
    wget -O netcdf-fortran.tar.gz https://github.com/Unidata/netcdf-fortran/archive/refs/tags/v4.5.2.tar.gz && \
    tar -xvf netcdf-fortran.tar.gz && \
    cd netcdf-fortran-4.5.2 && \
    export CPPFLAGS=-I/usr/lib/${ARCH}/include && \
    export LDFLAGS="-Wl,-rpath,/usr/lib/${ARCH}/lib -L/usr/lib/${ARCH}/lib -lnetcdf -lhdf5_hl -lhdf5" && \
    export FC='mpif90 -fallow-argument-mismatch' && \
    ./configure --prefix=/usr/lib/${ARCH}/ --enable-shared --enable-parallel-tests && \
    make -j"$(nproc)" && make install


# Python packages
# ---------------
RUN pip install matplotlib numpy==1.24.4 xarray cmocean einops mpi4py==3.1.5 && \
    pip install scipy==1.12.0 tqdm==4.66.1 && \
    pip install torch==2.2.0 --index-url https://download.pytorch.org/whl/cpu && \
    pip install Cython notebook jupyterlab ipykernel ipywidgets


# Eophis
# ------
RUN git clone --branch v1.1.0 https://github.com/meom-group/eophis ${LIB}/eophis_v1.1.0 && \
    cd ${LIB}/eophis_v1.1.0 && pip install .


# OASIS
# -----
ENV HOME=/usr/local/lib
RUN cd ${LIB} && \
    git clone https://gitlab.com/cerfacs/oasis3-mct.git ${LIB}/oasis3-mct && \
    cd ${LIB}/oasis3-mct/util/make_dir && \
    git checkout OASIS3-MCT_5.0 && \
    echo "include ${LIB}/eophis/.github/workflows/make.gnu" > make.inc && \
    make -f TopMakefileOasis3 pyoasis
ENV HOME=/home/jovyan


# XIOS2 without OASIS
# -----------------------------
RUN svn co --non-interactive --trust-server-cert-failures=unknown-ca,cn-mismatch,expired,not-yet-valid,other \
    --config-option servers:global:http-max-connections=1 \
    --config-option servers:global:http-timeout=120 \
    https://forge.ipsl.jussieu.fr/ioserver/svn/XIOS2/trunk ${LIB}/XIOS

RUN rm $LIB/XIOS/arch/arch-GCC_LINUX.env && \
    echo "export INC_DIR=/usr/lib/$ARCH/include" >> $LIB/XIOS/arch/arch-GCC_LINUX.env && \
    echo "export LIB_DIR=/usr/lib/$ARCH/lib" >> $LIB/XIOS/arch/arch-GCC_LINUX.env && \
    echo "export ZLIB_DIR=/usr/lib/" >> $LIB/XIOS/arch/arch-GCC_LINUX.env && \
    echo "export OPENMPI_INC_DIR=/usr/lib/$ARCH/openmpi/include" >> $LIB/XIOS/arch/arch-GCC_LINUX.env && \
    echo "export OPENMPI_LIB_DIR=/usr/lib/$ARCH/openmpi/lib" >> $LIB/XIOS/arch/arch-GCC_LINUX.env

RUN rm $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'NETCDF_INCDIR="-I $INC_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'NETCDF_LIBDIR="-L $LIB_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'NETCDF_LIB="-lnetcdff -lnetcdf"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'MPI_INCDIR="-I $OPENMPI_INC_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'MPI_LIBDIR="-L $OPENMPI_LIB_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'MPI_LIB="-lmpi"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'HDF5_INCDIR="-I $INC_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'HDF5_LIBDIR="-Wl,-rpath,$LIB_DIR -L$LIB_DIR -L $ZLIB_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'HDF5_LIB="-lhdf5_hl -lhdf5 -lz"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'BOOST_INCDIR="-I $BOOST_INC_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'BOOST_LIBDIR="-L $BOOST_LIB_DIR"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'BOOST_LIB=""' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'OASIS_ROOT="$LIB/oasis3-mct"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'OASIS_INCDIR="-I${OASIS_ROOT}/BLD/build-shared/lib/psmile.MPI1"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \
    echo 'OASIS_LIBDIR="-L${OASIS_ROOT}/BLD/lib"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path && \ 
    echo 'OASIS_LIB="-lpsmile.MPI1 -lscrip -lmct -lmpeu -loasis.cbind"' >> $LIB/XIOS/arch/arch-GCC_LINUX.path

RUN sed -i 's/%BASE_FFLAGS[[:space:]]\+-D__NONE__/%BASE_FFLAGS    -D__NONE__ -ffree-line-length-none/' $LIB/XIOS/arch/arch-GCC_LINUX.fcm

RUN sed -i 's/%CCOMPILER[[:space:]]\+mpicc/%CCOMPILER    mpicc -fPIC/' $LIB/XIOS/arch/arch-GCC_LINUX.fcm
RUN sed -i 's/%FCOMPILER[[:space:]]\+mpif90/%FCOMPILER     mpif90 -fPIC/' $LIB/XIOS/arch/arch-GCC_LINUX.fcm

RUN cd $LIB/XIOS && \
    ./make_xios --full --prod --arch GCC_LINUX --job 3 || echo 'DONE'


# XIOS2 with OASIS
# -----------------------
RUN  cp -r $LIB/XIOS $LIB/XIOS_OASIS

RUN cd $LIB/XIOS_OASIS && \
    ./make_xios --full --prod --arch GCC_LINUX --use_oasis oasis3_mct


# clean up
# --------
RUN rm -rf ${LIB}/hdf5* ${LIB}/netcdf*

# extra python packages
RUN pip install matplotlib numpy==1.24.4 xarray cmocean einops mpi4py==3.1.5
   pip install scipy==1.12.0 tqdm==4.66.1
   pip install torch==2.2.0 --index-url https://download.pytorch.org/whl/cpu

# permissions
# -----------
ENV LD_LIBRARY_PATH=/usr/local/lib/oasis3-mct/BLD/lib:/usr/local/lib/XIOS/lib:/usr/local/lib/XIOS_OASIS/lib
RUN cd $LIB && chown -R 1000:100 .
