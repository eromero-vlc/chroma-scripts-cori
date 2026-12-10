
# num_args ...
# Return the number of arguments

num_args() {
	echo $#
}

# take_first ...
# Return the first argument
take_first() {
	echo ${1}
}

# Return useful variables for grouping
get_grouping_vars() {
	# Set phase groups
	phase_groups="$( get_all_phases )"

	# Set mom groups
	#[ ${run_onthefly} != yes ] && max_moms_per_job=1

	# Set tsep groups
	if [ ${redstar_3pt} == yes ] ; then
		tsep_groups="$( for tsep in $gprop_t_seps ; do echo $tsep ; done | sort -u -n )"
		[ x${max_tseps_per_job} == x ] && max_tseps_per_job="$( num_args $tsep_groups )"
		if [ $do_2pt_together_with_3pt == yes ] ; then
			do_2pt_on_tsep_group="`take_first $tsep_groups`"
		else
			do_2pt_on_tsep_group=0
		fi
	else
		tsep_groups=0
		max_tseps_per_job=1
		do_2pt_on_tsep_group=0
	fi
}

get_t_seps() {
	if [ ${redstar_3pt} != yes ] ; then
		echo $tsep_groups
	elif [ $do_2pt_together_with_3pt != yes ] ; then
		echo 0
		k_split $max_tseps_per_job $tsep_groups
	else
		k_split $max_tseps_per_job $tsep_groups
	fi
}

# Return the negative of a momentum
neg_mom() {
	echo $(( -$1 )) $(( -$2 )) $(( -$3 ))
}

# Return the negative of a pair of momenta
neg_mom_mom() {
	echo $(( -$1 )) $(( -$2 )) $(( -$3 )) $(( -$4 )) $(( -$5 )) $(( -$6 ))
}

# mom_word momx0 momy0 momz0 [momx1 momy1 momz1]
# Return a single word representing a momentum (transfer)
mom_word() {
	[ $# == 3 ] && echo ${1}_${2}_${3}
	[ $# == 6 ] && echo ${1}_${2}_${3}_${4}_${5}_${6}
	[ $# == 7 ] && echo ${1}_${2}_${3}_${4}_${5}_${6}_${7}
	[ $# == 9 ] && echo ${1}_${2}_${3}_${4}_${5}_${6}_${7}_${8}_${9}
}

# Return whether a pair of momenta is canonical
is_canonical() {
	if [ $1 -ne 0 ] ; then
		[ $1 -gt 0 ] && return 0
	elif [ $2 -ne 0 ] ; then
		[ $2 -gt 0 ] && return 0
	elif [ $3 -ne 0 -o $# -eq 3 ] ; then
		[ $3 -ge 0 ] && return 0
	elif [ $4 -ne 0 ] ; then
		[ $4 -gt 0 ] && return 0
	elif [ $5 -ne 0 ] ; then
		[ $5 -gt 0 ] && return 0
	elif [ $6 -ne 0 ] ; then
		[ $6 -ge 0 ] && return 0
	fi
	return 1
}

# Given a pair of momenta, if may return it negated if it is not canonical
make_canonical() {
	if is_canonical $( mom_auto_phase $@ ) ; then
		echo $@
	else
		neg_mom_mom $@
	fi
}

# Return the list of phases associated to a momentum/pair of momenta
mom_auto_phase() {
	for p in $redstar_auto_phasing ; do
		for i in ${@}; do
			echo -n $(( i <= -4 ? -p : ( i <= 3 ? 0 : p ) )) ""
		done
		echo
	done
}

# Return a canonized version of a momentum for redstar
momtype() {
	for i in $@; do echo $i; done | tr -d '-' | sort -nr | tr '\n' ' '
}

# mom_fly momx0 momy0 momz0 [momx1 momy1 momz1] 
# Return a canonical direction of mom0 - mom1 and the phasing
mom_fly() {
	if [ $# == 3 ]; then
		echo $1 $2 $3
	elif [ $# == 6 ]; then
		echo $(( $1-$4 )) $(( $2-$5 )) $(( $3-$6 ))
	fi
}

# Return a list of correlation functions as follows:
# phased_snk phased_src mom_snk mom_src [2pt|3pt]
get_all_corr() {
	[ ${redstar_3pt} == yes ] && echo "$redstar_3pt_snkmom_srcmom" | while read momij; do
		echo $momij 3pt
	done | sort -u
	[ ${redstar_2pt} == yes ] && echo "$redstar_2pt_moms" | while read momij; do
		echo $momij 2pt
	done | sort -u
}

# Return a pair of phases for a given line returned by `get_all_corr`
get_phase_from_corr_line() {
	echo ${1} ${2} ${3} ${4} ${5} ${6}
}

# Return a pair of momenta for a given line returned by `get_all_corr`
get_mom_from_corr_line() {
	echo ${7} ${8} ${9} ${10} ${11} ${12}
}

# Return either 2pt or the insertion operator for a given line returned by `get_all_corr`
get_type_from_corr_line() {
	echo ${13}
}

# Return all pair of phases returned by `get_all_corr`
get_all_phases() {
	local l
	local phase_src
	local phase
	get_all_corr | while read l ; do
		[ $(num_args $l ) -gt 0 ] || continue
		local phase_snk_src="$( get_phase_from_corr_line $l )"
		echo $( mom_word $( get_source $phase_snk_src ) ) $( mom_word $phase_snk_src )
	done | sort -u | while read phase_src phase ; do
		echo $phase
	done
}

# Return a word for each line returned by `get_all_corr` such that matches an input phase
word_moms_filtered_by_phases() {
	local l
	get_all_corr | while read l ; do
		for phase in $@ ; do
			if [ $(num_args $l ) -gt 0 -a $( mom_word $( get_phase_from_corr_line $l ) ) == $phase ] ; then
				echo $phase $( mom_word $( get_mom_trans_from_corr_line $l ) ) $( mom_word_esp $l )
			fi
		done
	done | sort -u | while read phase mom_trans mom ; do
		echo $mom
	done
}

# Return the pair of phases for a given list of words representing lines returned by `get_all_corr`
get_phases_in_3pt_mom_group() {
	local l
	for l in $@ ; do
		[ $( num_args ${l//\~/ } ) == 13 ] && [ $( get_type_from_corr_line ${l//\~/ } ) != 2pt ] && mom_word $( get_phase_from_corr_line ${l//\~/ } )
	done | sort -u
}

# Return the word associated to a line returned by `get_all_corr`
mom_word_esp() {
	echo ${1}~${2}~${3}~${4}~${5}~${6}~${7}~${8}~${9}~${10}~${11}~${12}~${13}
}

# Return words associated to the given input words representing lines returned by `get_all_corr`
get_corr_lines() {
	local l
	for l in $@ ; do
		if [ $( get_type_from_corr_line ${l//\~/ } ) == 2pt ] ; then
			mom_word_esp ${l//\~/ } 2pt
		else
			for ins in $redstar_insertion_operators ; do
				mom_word_esp $( get_phase_from_corr_line ${l//\~/ } ) $( get_mom_from_corr_line ${l//\~/ } ) $ins
			done
		fi
	done
}

# pdf_or_gpd momx0 momy0 momz0 momx1 momy1 momz1
# Return pdf if the sink and source momenta are equal, and gpd otherwise
pdf_or_gpd() {
	if [ $(( ( $1 == $4 ) && ( $2 == $5 ) && ( $3 == $6 ) && ( ($1 == 0)+($2 == 0)+($3==0) >= 2 ) )) != 0 ] ; then
		echo pdf
	else
		echo gpd
	fi
}

# filter_moms_by_kind kind words...
# Return the words (as returned by `word_moms_filtered_by_phases`) whose
# sink/source momenta are of the given kind, pdf or gpd (see `pdf_or_gpd`)
filter_moms_by_kind() {
	local kind="$1"
	local w
	shift
	for w in "$@" ; do
		[ "$( pdf_or_gpd $( get_mom_from_corr_line ${w//\~/ } ) )" == "$kind" ] && echo $w
	done
}

# filter_moms_by_type "types" words...
# Return the words (as returned by `word_moms_filtered_by_phases`) whose
# corr type (2pt or 3pt) is one of the given types
filter_moms_by_type() {
	local types="$1"
	local w t
	shift
	for w in "$@" ; do
		for t in $types ; do
			[ "$( get_type_from_corr_line ${w//\~/ } )" == "$t" ] && echo $w
		done
	done
}

# pdf_gpd_mom_leader words...
# Return the first momentum word (pdfs first, then gpds) among words returned by `word_moms_filtered_by_phases`.
# It names the single redstar chroma task and its corr file for a phase and tsep group
pdf_gpd_mom_leader() {
	take_first $( filter_moms_by_kind pdf "$@" ) $( filter_moms_by_kind gpd "$@" )
}

auto_phase_moms() {
	while read l ; do
		[ $( num_args $l ) != 6 ] && continue
		momi="$( get_sink $l )"
		momj="$( get_source $l )"
		mom_auto_phase $momi | while read phasei ; do
			mom_auto_phase $momj | while read phasej ; do
				echo $phasei $phasej $momi $momj
			done
		done
	done
}

# Return the sink from a give pair of momenta/phases
get_sink() {
	echo $1 $2 $3
}

# Return the source from a give pair of momenta/phases
get_source() {
	echo $4 $5 $6
}

get_mom_trans_from_corr_line() {
	mom_fly $( get_mom_from_corr_line $@ )
}

# shuffle_t_source cfg [t_size t_source]
shuffle_t_source() {
	local cfg t_size t_source t_shift
	cfg="$1"
	t_size="${2:-0}"
	t_source="${3:-0}"
	t_shift="$( perl -e " 
  srand($cfg);

  # Call a few to clear out junk                                                                                                          
  foreach \$i (1 .. 20)
  {
    rand(1.0);
  }
  \$t_shift = int(rand($t_size));
  print \"\$t_shift\\n\"
")"
	if [ $t_size == 0 ]; then
		echo $t_shift
	else
		echo "$(( (t_source + t_shift) % t_size ))"
	fi
}

# k_split n args...
# Return args... broken in different lines with up to <n> elements in each line
k_split() {
	local n i f
	n="$1"
	shift
	i="0"
	for f in "$@" "__last_file__"; do
		if [ $f != "__last_file__" ]; then
			echo -n "$f "
			i="$(( i+1 ))"
			if [ $i == $n ]; then
				i="0"
				echo
			fi
		else
			[ $i != 0 ] && echo
		fi
	done
}

# k_split n args...
# Return args... broken in different up to <n> lines
k_split_lines() {
	local n i f num_args line
	n="$1"
	shift
	num_args="$#"
	i=0
	line=0
	for f in "$@" "__last_file__"; do
		if [ $f != "__last_file__" ]; then
			echo -n "$f "
			i="$(( i+1 ))"
			if [ $i == $(( num_args/n + (line<num_args%n ? 1 : 0) )) ]; then
				i="0"
				line="$(( line+1 ))"
				echo
			fi
		else
			[ $i != 0 ] && echo
		fi
	done
}

# my_srun output_file command_args...
# Print the commands to run with mpi
my_srun() {
	output="$1"
	shift
	if [ $srun_aggregate == yes ] ; then
		echo "[ \$SLURM_PROCID == 0 ] &&" $* "&>" $output
		echo "[ \$SLURM_PROCID != 0 ] &&" $* 
	else
		echo "srun \$MY_SRUN_ARGS" $* "&>" $output
	fi
}

emit_clean_commnads() {
	for f in "$@" ; do
		rm_f="${f#afs:}"
		mkdir_f="${rm_f%\*}"
		echo "rm -f $rm_f"
		echo "mkdir -p `dirname $mkdir_f`"
	done
}
