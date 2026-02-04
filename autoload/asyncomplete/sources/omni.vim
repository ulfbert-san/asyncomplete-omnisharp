if get(g:, 'loaded_autoload_asyncomplete_sources_omni')
  finish
endif

let g:loaded_autoload_asyncomplete_sources_omni = 1
let s:save_cpo = &cpo
set cpo&vim

" Caching-System (Visual Studio Style)
let s:completion_cache = {}
let s:cache_max_size = 1000
let s:last_context = ''

function! asyncomplete#sources#omni#get_source_options(opts) abort  
  return extend({
        \ 'config': {
        \   'show_source_kind': 1
        \ }
        \}, a:opts)
endfunction

function! asyncomplete#sources#omni#completor(opt, ctx) abort
  try
    let l:col = a:ctx['col']
    let l:typed = a:ctx['typed']
    
    let l:startcol = s:call_omnifunc(1, '')
    if l:startcol < 0
      return
    elseif l:startcol > l:col
      let l:startcol = l:col
    endif

    let l:base = l:typed[l:startcol : l:col]
    
    " Visual Studio Style: Caching für bessere Performance
    " Da der Completor nur beim ersten Buchstaben aufgerufen wird,
    " cachen wir basierend auf dem Kontext (nicht dem base)
    let l:context_key = l:typed[0:l:startcol-1]  " Kontext vor dem aktuellen Wort
    let l:cache_key = l:context_key  " Cache nur nach Kontext, nicht nach base
    
    " Prüfe Cache zuerst (wie Visual Studio)
    if has_key(s:completion_cache, l:cache_key)
        let l:full_matches = s:completion_cache[l:cache_key]
        
        " Filtere die gecachte Liste basierend auf dem aktuellen base
        let l:matches = []
        for item in l:full_matches
            let l:word = type(item) == type({}) ? get(item, 'word', '') : string(item)
            if l:base == '' || tolower(l:word[0:len(l:base)-1]) ==# tolower(l:base)
                call add(l:matches, item)
            endif
        endfor
        
        call asyncomplete#log('omni', 'info', 'Cache hit for: ' . l:cache_key)
    else
        " Cache alles was der Server zurückgibt (Visual Studio Style)
        " Keine Mindestlänge - der Completor wird nur beim ersten Buchstaben aufgerufen
        
        let l:matches = s:call_omnifunc(0, l:base)
        
        " Cache die Ergebnisse (Visual Studio Style)
        if len(s:completion_cache) >= s:cache_max_size
            " Cache ist voll, entferne älteste Einträge
            let s:completion_cache = {}
        endif
        let s:completion_cache[l:cache_key] = l:matches
        call asyncomplete#log('omni', 'info', 'Cache miss, stored: ' . l:cache_key)
    endif

    " Gib alle Matches weiter - Filterung erfolgt über CompleteChanged
    call asyncomplete#complete(a:opt['name'], a:ctx, l:startcol + 1, l:matches)

  catch
    call asyncomplete#log('omni', 'error', v:exception)
  endtry
endfunction

function! s:call_omnifunc(...) abort
  let cursor = getpos('.')
  try
    if &omnifunc == 'v:lua.vim.lsp.omnifunc'
      return v:lua.vim.lsp.omnifunc(a:1, a:2)
    else
      return call(&omnifunc, a:000)
    endif
  finally
    call setpos('.', cursor)
  endtry
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
