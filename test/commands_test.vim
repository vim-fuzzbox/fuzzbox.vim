vim9script

import 'libtinytest.vim' as tt
import './helper.vim' as h
var fs = has('win32') ? '\' : '/'

tt.Setup = h.Setup
tt.Teardown = h.Teardown

def Test_FuzzyFiles()
    h.Execute('FuzzyFiles')
    h.Type('filesfoo')
    h.Enter()
    assert_equal($'files{fs}foo.txt', bufname())
enddef

def Test_FuzzyFiles_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    h.Execute('FuzzyFiles')
    h.Type('filesfoo')
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyFiles_OpenVSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    h.Execute('FuzzyFiles')
    h.Type('filesfoo')
    h.Type("\<C-V>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyFiles_OpenTab()
    var tabpage_before = tabpagenr()
    var tabcount_before = tabpagenr('$')
    h.Execute('FuzzyFiles')
    h.Type('filesfoo')
    h.Type("\<C-T>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(tabcount_before + 1, tabpagenr('$'))
    assert_notequal(tabpage_before, tabpagenr())
    tabclose
enddef

# A buffer for a file with the same relative path in the current directory must
# not be opened instead of the selected file when using the cwd option
def Test_FuzzyFiles_Open_Cwd()
    var expected = fnamemodify($'files{fs}foo.txt', ':p')
    for key in ["\<CR>", "\<C-S>", "\<C-V>", "\<C-T>"]
        edit foo.txt
        fuzzbox#Launch('files', { cwd: getcwd() .. '/files' })
        h.Wait()
        h.Type('foo')
        h.Type(key)
        assert_equal(expected, expand('%:p'), 'key: ' .. strtrans(key))
        if key != "\<CR>"
            close
        endif
    endfor
enddef

def Test_FuzzyFiles_SendToQuickfix()
    h.Execute('FuzzyFiles')
    h.Type('filesfoo')
    h.Type("\<C-Q>")
    cwindow
    assert_notequal(stridx(getline('.'), $'files{fs}foo.txt'), -1)
    assert_equal(1, len(getqflist()))
    cclose
enddef

def Test_FuzzyFiles_LineSplitAcrossOutput()
    if has('win32')
        return
    endif
    # command to mimic a line split over two messages from the channel
    fuzzbox#Launch('files', {
        command: 'sh -c "echo files/foo.txt; printf files/sp; sleep 0.05; echo am.txt"'
    })
    sleep 200m
    h.Type("\<C-Q>")
    var names = getqflist()->mapnew((_, e) => bufname(e.bufnr))->sort()
    assert_equal([$'files{fs}foo.txt', $'files{fs}spam.txt'], names)
    cclose
enddef

def Test_FuzzyGrep()
    h.Execute('FuzzyGrep')
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Enter()
    assert_equal($'files{fs}spam.txt', bufname())
enddef

def Test_FuzzyGrep_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    h.Execute('FuzzyGrep')
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Type("\<C-S>")
    assert_equal($'files{fs}spam.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

# CTRL-O should go straight back to the previous file after opening a result
def Test_FuzzyGrep_JumpBack()
    edit files/foo.txt

    h.Execute('FuzzyGrep')
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Enter()
    assert_equal($'files{fs}spam.txt', bufname())
    execute "normal! \<C-O>"
    assert_equal($'files{fs}foo.txt', bufname())

    h.Execute('FuzzyGrep')
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Type("\<C-S>")
    assert_equal($'files{fs}spam.txt', bufname())
    execute "normal! \<C-O>"
    assert_equal($'files{fs}foo.txt', bufname())
    close

    h.Execute('FuzzyGrep')
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Type("\<C-T>")
    assert_equal($'files{fs}spam.txt', bufname())
    execute "normal! \<C-O>"
    assert_equal($'files{fs}foo.txt', bufname())
    tabclose
enddef

def Test_FuzzyGrep_SendToQuickfix()
    h.Execute('FuzzyGrep')
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Type("\<C-Q>")
    cwindow
    assert_notequal(stridx(getline('.'), $'files{fs}spam.txt'), -1)
    assert_notequal(stridx(getline('.'), 'ham'), -1)
    assert_equal(1, len(getqflist()))
    cclose
enddef

# Paths must be resolved using the cwd option, see issue #158. This applies to
# any selector using the default send to quickfix action with a cwd option, e.g.
# files and mru, FuzzyGrep is just used as an example
def Test_FuzzyGrep_SendToQuickfix_Cwd()
    fuzzbox#Launch('grep', { cwd: getcwd() .. '/files' })
    h.Wait()
    h.Type('spam')
    h.Type('ham')
    h.Type('eggs')
    h.Type("\<C-Q>")
    assert_equal(1, len(getqflist()))
    cfirst
    assert_equal(fnamemodify($'files{fs}spam.txt', ':p'), expand('%:p'))
    cclose
enddef

def Test_FuzzyGrep_LineSplitAcrossOutput()
    if has('win32')
        return
    endif
    # command to mimic a line split over two messages from the channel
    fuzzbox#Launch('grep', {
        command: 'sh -c "printf files/spam.; sleep 0.05; printf txt:1:1:spam"'
    })
    h.Wait()
    h.Type('spam')
    sleep 100m
    h.Type("\<C-Q>")
    var qf = getqflist()
    assert_equal(1, len(qf))
    assert_equal($'files{fs}spam.txt', bufname(qf[0].bufnr))
    cclose
enddef

def Test_FuzzyBuffers()
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyBuffers')
    h.Type('filesfoo')
    h.Enter()
    assert_equal($'files{fs}foo.txt', bufname())
enddef

def Test_FuzzyBuffers_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyBuffers')
    h.Type('filesfoo')
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyBuffers_DeleteBuffer()
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyBuffers')
    h.Type('filesfoo')
    assert_true(buflisted($'files{fs}foo.txt'))
    h.Type("\<C-L>")
    assert_false(buflisted($'files{fs}foo.txt'))
    h.Escape()
enddef

def Test_FuzzyInBuffer()
    edit files/foo.txt
    h.Type('o')
    h.Type('spam' .. 'ham' .. 'eggs')
    h.Escape()
    h.Execute('FuzzyInBuffer')
    h.Type('foo')
    h.Enter()
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(1, line('.'))
    h.Type('u')
    write
enddef

def Test_FuzzyInBuffer_SendToQuickfix()
    edit files/foo.txt
    h.Execute('FuzzyInBuffer')
    h.Type("\<C-Q>")
    cwindow
    assert_notequal(stridx(getline('.'), $'files{fs}foo.txt'), -1)
    assert_notequal(stridx(getline('.'), 'bar'), -1)
    cclose
enddef

def Test_FuzzyMru()
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyMru')
    h.Type('filesfoo')
    h.Enter()
    assert_equal($'files{fs}foo.txt', bufname())
enddef

def Test_FuzzyMru_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyMru')
    h.Type('filesfoo')
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyMru_SendToQuickfix()
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyMru')
    h.Type('filesfoo')
    h.Type("\<C-Q>")
    cwindow
    assert_notequal(stridx(getline('.'), $'files{fs}foo.txt'), -1)
    cclose
enddef

# Toggling scope changes what paths are relative to, so the cwd used to resolve
# them must change too, both when showing all files and when toggled back to cwd
def Test_FuzzyMru_ToggleScope_Cwd()
    var expected = fnamemodify($'files{fs}foo.txt', ':p')
    for [toggle, input] in [["\<C-Y>", 'filesfoo'], ["\<C-Y>\<C-Y>", 'foo']]
        for key in ["\<CR>", "\<C-Q>"]
            edit files/foo.txt
            edit files/spam.txt
            fuzzbox#Launch('mru', { cwd: getcwd() .. fs .. 'files' })
            h.Wait()
            h.Type(toggle)
            # options are rebuilt on resize, must not lose the change to cwd
            doautocmd VimResized
            h.Type(input)
            h.Type(key)
            if key == "\<C-Q>"
                # open the first result, to check its path below
                cfirst
                cclose
            endif
            assert_equal(expected, expand('%:p'), strtrans(toggle .. ' ' .. key))
        endfor
    endfor
enddef

# Only files inside cwd should be listed, not files in a directory with a name
# starting with the same characters, or with the cwd path nested inside it
def Test_FuzzyMru_CwdFilter()
    if has('win32')
        return
    endif
    var tmpdir = resolve(tempname())
    var cwd = tmpdir .. '/foo'
    var nested = tmpdir .. '/backup' .. cwd
    for dir in [cwd, tmpdir .. '/foobar', nested]
        mkdir(dir, 'p')
        writefile(['test'], dir .. '/test.txt')
        execute 'edit ' .. dir .. '/test.txt'
    endfor
    # filtered on start, and when toggled back to cwd
    for toggle in ['', "\<C-Y>\<C-Y>"]
        fuzzbox#Launch('mru', { cwd: cwd })
        h.Wait()
        h.Type(toggle)
        h.Type("\<C-Q>")
        var files = getqflist()->map((_, val) => fnamemodify(bufname(val.bufnr), ':p'))
        assert_equal([cwd .. '/test.txt'], files, 'toggle: ' .. strtrans(toggle))
        cclose
    endfor
    delete(tmpdir, 'rf')
enddef

def Test_FuzzyQuickfix()
    execute $'vimgrep /foo\|spam/j files{fs}*.txt'
    cclose
    h.Execute('FuzzyQuickfix')
    h.Type("spam")
    h.Enter()
    assert_equal($'files{fs}spam.txt', bufname())
enddef

def Test_FuzzyQuickfix_OpenSplit()
    execute $'vimgrep /foo\|spam/j files{fs}*.txt'
    cclose
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    h.Execute('FuzzyQuickfix')
    h.Type('foo')
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyQuickfix_SendToQuickfix()
    execute $'vimgrep /foo\|spam/j files{fs}*.txt'
    h.Execute('FuzzyQuickfix')
    h.Type("spam")
    h.Type("\<C-Q>")
    cwindow
    assert_notequal(stridx(getline('.'), $'files{fs}spam.txt'), -1)
    assert_equal(1, len(getqflist()))
    cclose
enddef

def Test_FuzzyLoclist()
    execute $'lvimgrep /foo\|spam/j files{fs}*.txt'
    lclose
    h.Execute('FuzzyLoclist')
    h.Type('spam')
    h.Enter()
    assert_equal($'files{fs}spam.txt', bufname())
    setloclist(0, [], 'f')
enddef

def Test_FuzzyLoclist_OpenSplit()
    execute $'lvimgrep /foo\|spam/j files{fs}*.txt'
    lclose
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    h.Execute('FuzzyLoclist')
    h.Type('foo')
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
    setloclist(0, [], 'f')
enddef

def Test_FuzzyMarks()
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyMarks')
    h.Type("'spam")
    h.Enter()
    assert_equal($'files{fs}spam.txt', bufname())
enddef

def Test_FuzzyMarks_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    edit files/foo.txt
    h.Execute('FuzzyMarks')
    h.Type("'foo")
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
enddef

def Test_FuzzyMarks_OpenSplit_Modified()
    edit files/foo.txt
    setline(1, ['one', 'two', 'three'])
    cursor(3, 1)
    normal! ma
    cursor(1, 1)
    h.Execute('FuzzyMarks')
    h.Type('three')
    h.Type("\<C-S>")
    assert_equal('three', getline('.'))
    close
enddef

def Test_FuzzyJumps()
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyJumps')
    h.Type("filesfoo")
    h.Enter()
    assert_equal($'files{fs}foo.txt', bufname())
enddef

def Test_FuzzyJumps_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    edit files/foo.txt
    edit files/spam.txt
    h.Execute('FuzzyJumps')
    h.Type("filesfoo")
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyChanges()
    edit files/foo.txt
    h.Type('ddu')
    write
    h.Execute('FuzzyChanges')
    h.Type("filesfoo")
    h.Enter()
    assert_equal($'files{fs}foo.txt', bufname())
enddef

def Test_FuzzyChanges_OpenSplit()
    var winnr_before = winnr()
    var wincount_before = winnr('$')
    edit files/foo.txt
    h.Type('ddu')
    write
    h.Execute('FuzzyChanges')
    h.Type("filesfoo")
    h.Type("\<C-S>")
    assert_equal($'files{fs}foo.txt', bufname())
    assert_equal(wincount_before + 1, winnr('$'))
    assert_notequal(winnr_before, winnr())
    close
enddef

def Test_FuzzyTags()
    if !executable('ctags') || system('ctags --version') !~? 'Universal'
        return
    endif
    # not named tags, to avoid overwriting any existing tags file
    var tagsfile = 'fuzzytags.tmp'
    # ignore any user config, e.g. in ~/.ctags.d, must be the first option
    system($'ctags --options=NONE -f {tagsfile} -R files')
    var tags_before = &tags
    &tags = tagsfile
    h.Execute('FuzzyTags')
    h.Type('hello')
    # no autocmds, to avoid waiting for a language server started for the file
    noautocmd h.Enter()
    &tags = tags_before
    delete(tagsfile)
    assert_equal(fnamemodify($'files{fs}hello.c', ':p'), expand('%:p'))
    assert_equal('void hello(void)', getline('.'))
enddef

def Test_FuzzyTags_Modified()
    edit files/foo.txt
    setline(1, ['one', 'two', 'three'])
    # not named tags, to avoid overwriting any existing tags file
    writefile(["three\tfiles/foo.txt\t/^three$/"], 'fuzzytags.tmp')
    setlocal tags=fuzzytags.tmp
    h.Execute('FuzzyTags')
    delete('fuzzytags.tmp')
    h.Type('three')
    h.Enter()
    assert_equal('three', getline('.'))
enddef

def Test_FuzzyHighlights()
    h.Execute('FuzzyHighlights')
    h.Type('ErrorMsg')
    h.Enter()
    assert_equal('ErrorMsg', getreg(v:register))
enddef

tt.Run('Fuzzy*')
