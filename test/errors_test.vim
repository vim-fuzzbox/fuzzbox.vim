vim9script

import 'libtinytest.vim' as tt
import './helper.vim' as h

tt.Setup = h.Setup
tt.Teardown = h.Teardown

var selected: string

# Errors must not leave popups open, or prevent another selector being opened
def AssertNotStuck()
    assert_equal([], popup_list())
    selected = ''
    fuzzbox#Select(['foo', 'bar'], { select_cb: (_, result) => {
        selected = result
    } })
    h.Type('bar')
    h.Enter()
    assert_equal('bar', selected)
    assert_equal([], popup_list())
enddef

def Test_Errors_CloseCallback()
    fuzzbox#Select(['foo', 'bar'], { close_cb: (_) => {
        throw 'error in close_cb'
    } })
    h.Escape()
    AssertNotStuck()
enddef

def Test_Errors_UserAutocmds()
    for event in ['FuzzboxOpening', 'FuzzboxOpened', 'FuzzboxClosing', 'FuzzboxClosed']
        execute $'autocmd User {event} ++once throw "error in {event}"'
        fuzzbox#Select(['foo', 'bar'])
        h.Escape()
        AssertNotStuck()
    endfor
enddef

def Test_Errors_InvalidTitles()
    for opts in [{ menu_title: 123 }, { prompt_title: 123 }]
        fuzzbox#Select(['foo', 'bar'], opts)
        h.Wait()
        AssertNotStuck()
    endfor
enddef

tt.Run('Errors*')
