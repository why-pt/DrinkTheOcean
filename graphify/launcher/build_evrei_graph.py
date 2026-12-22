#!/usr/bin/env python3
"""Offline Graphify adapter for Godot 4: AST via tree-sitter-language-pack.
No game files changed; no remote model. Dynamic dispatch deliberately unresolved.
"""
import argparse, collections, hashlib, json, re
from pathlib import Path
from tree_sitter_language_pack import get_parser
from graphify import build, cluster, analyze, export, report, extract
from graphify.validate import validate_extraction
from importlib.metadata import version

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("project",type=Path); ap.add_argument("output",type=Path)
    opt=ap.parse_args(); root=opt.project.resolve(); out=opt.output.resolve(); out.mkdir(parents=True,exist_ok=True)
    parser=get_parser("gdscript")
    files=[p for p in sorted(root.rglob("*")) if p.is_file() and not p.is_symlink() and not any(x.startswith(".") for x in p.relative_to(root).parts)]
    rels={p.relative_to(root).as_posix():p for p in files}
    gd=[p for p in rels if p.endswith(".gd")]
    resources=[p for p in rels if p.endswith((".tscn",".tres",".gdshader",".gdshaderinc")) or p=="project.godot"]
    nodes={}; edges={}; tree={}; src={}; methods={}; class_names=collections.defaultdict(list); aliases={}; parse_errors=[]; dynamic=0
    def fid(f):return "godot-file:"+f
    def node(i,label,f,line,kind):
        nodes[i]={"id":i,"label":label,"source_file":f,"source_location":f"L{line}","file_type":"code","kind":kind,"_origin":"ast"}
        return i
    def file(f):return node(fid(f),f,f,1,"file")
    def edge(a,b,rel,f,line,conf="EXTRACTED"):
        if a==b:return
        key=(a,b,rel)
        d={"source":a,"target":b,"relation":rel,"source_file":f,"source_location":f"L{line}","confidence":conf,"confidence_score":1.0 if conf=="EXTRACTED" else 0.8,"_origin":"ast"}
        old=edges.get(key)
        if old is None or (old["confidence"]=="INFERRED" and conf=="EXTRACTED"):edges[key]=d
    def txt(f,n):return src[f][n.start_byte:n.end_byte].decode("utf-8",errors="replace") if n else ""
    def walk(n):
        yield n
        for c in n.named_children:yield from walk(c)
    def line(n):return n.start_point.row+1
    def symbol_id(f,scope,name):return "godot-symbol:"+f+"::"+(".".join(scope)+ "." if scope else "")+name
    def name_of(f,n):return "_init" if n.type=="constructor_definition" else txt(f,n.child_by_field_name("name") or next((c for c in n.named_children if c.type=="name"),None))
    def literal_resource(f,n):
        if not n:return None
        if n.type=="string":
            s=txt(f,n).strip("\"'")
            if s.startswith("res://") and s[6:] in rels:return s[6:]
        return None
    def read_call(f,n):
        ch=n.named_children
        if not ch or ch[0].type!="identifier":return "",None
        args=next((x for x in ch[1:] if x.type=="arguments"),None)
        return txt(f,ch[0]),args
    def alias_target(f,n):
        if n and n.type=="call":
            cal,args=read_call(f,n)
            if cal in ("load","preload") and args and args.named_children:return literal_resource(f,args.named_children[0])
        return None
    for f in gd+resources:file(f)
    for f in gd:
        src[f]=rels[f].read_bytes(); rootnode=parser.parse(src[f]).root_node;tree[f]=rootnode
        if rootnode.has_error:
            parse_errors.append({"file":f,"lines":[line(n) for n in walk(rootnode) if n.type=="ERROR" or n.is_missing][:20]})
        methods[f]={};aliases[f]={}
        for n in rootnode.named_children:
            if n.type=="class_name_statement":
                name=name_of(f,n)
                if name:class_names[name].append(f);k=symbol_id(f,(),name);node(k,name,f,line(n),"class");edge(fid(f),k,"contains",f,line(n))
            if n.type=="const_statement":
                target=alias_target(f,n.child_by_field_name("value"));name=name_of(f,n)
                if target and name:aliases[f][name]=target
        def defs(n,scope=(),owner=None):
            if n.type in ("class_definition","function_definition","constructor_definition","signal_statement"):
                name=name_of(f,n)
                if name:
                    k=symbol_id(f,scope,name);kind={"class_definition":"class","function_definition":"function","constructor_definition":"function","signal_statement":"signal"}[n.type]
                    node(k,".".join((*scope,name))+("()" if kind=="function" else ""),f,line(n),kind);edge(owner or fid(f),k,"contains",f,line(n))
                    if kind=="function":methods[f][(scope,name)]=k;return
                    if kind=="class":scope=(*scope,name);owner=k
            for c in n.named_children:defs(c,scope,owner)
        defs(rootnode)
    def resolve_class(name):return class_names[name][0] if len(class_names.get(name,[]))==1 else None
    for f in gd:
        def refs(n,scope=(),owner=None):
            nonlocal dynamic
            if n.type=="class_definition":
                name=name_of(f,n)
                if name:scope=(*scope,name)
            if n.type in ("function_definition","constructor_definition"):
                name=name_of(f,n)
                if name:owner=methods[f].get((scope,name),owner)
            owner=owner or fid(f)
            if n.type=="extends_statement":
                ch=n.named_children
                target=literal_resource(f,ch[0]) if ch else None
                if not target and ch:target=resolve_class(txt(f,ch[0]))
                if target:edge(owner,file(target),"inherits",f,line(n))
            if n.type=="call":
                name,args=read_call(f,n)
                if name in ("load","preload") and args and args.named_children:
                    target=literal_resource(f,args.named_children[0])
                    if target:
                        edge(owner,file(target),"imports",f,line(n))
                        edge(fid(f),file(target),"imports",f,line(n))
                elif name:
                    target=methods[f].get((scope,name))
                    if target:edge(owner,target,"calls",f,line(n),"INFERRED")
            if n.type=="attribute":
                ch=n.named_children
                if len(ch)==2 and ch[0].type in ("identifier","self") and ch[1].type=="attribute_call":
                    rec=txt(f,ch[0]);name,_=read_call(f,ch[1])
                    dest=f if rec=="self" else aliases[f].get(rec) or resolve_class(rec)
                    if dest in methods:
                        target=methods[dest].get((scope if dest==f else (),name))
                        if target:edge(owner,target,"calls",f,line(n),"INFERRED")
                        elif name=="new":
                            ctor=methods[dest].get(((),"_init"))
                            edge(owner,ctor or file(dest),"calls" if ctor else "references",f,line(n),"INFERRED")
                        else:dynamic+=1
                    else:dynamic+=1
            for c in n.named_children:refs(c,scope,owner)
        refs(tree[f])
        # Recovery only for explicit single-line assignment of a literal resource.
        # AST errors can swallow this exact safe form (e.g. multiline UI string above it).
        for i,s in enumerate(src[f].decode("utf-8",errors="replace").splitlines(),1):
            m=re.match(r"""^\s*(?:(?:var|const)\s+)?[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*\s*(?::=|=)\s*(?:preload|load)\(\s*["']res://([^"']+)["']\s*\)\s*(?:#.*)?$""",s)
            if m and m[1] in rels and ("godot-file:"+f,"godot-file:"+m[1],"imports") not in edges:
                edge(fid(f),file(m[1]),"imports",f,i)

    # Scene, resource and project config external paths are explicit. Shader includes only.
    for f in resources:
        for i,s in enumerate(rels[f].read_text(encoding="utf-8",errors="replace").splitlines(),1):
            if s.lstrip().startswith(("#","//",";")) and not s.lstrip().startswith("#include"):continue
            for r in re.findall(r'["\']res://([^"\']+)["\']',s):
                if r in rels:edge(fid(f),file(r),"references",f,i)
    # Official Graphify handles Python and other supported source formats.
    standard=[p for f,p in rels.items() if p.suffix in (".py",".cs",".js",".ts",".sh",".ps1")]
    native=extract.extract(standard,root=root,cache_root=out,parallel=False) if standard else {"nodes":[],"edges":[]}
    all_data={"nodes":list(nodes.values())+native["nodes"],"edges":list(edges.values())+native["edges"]}
    # Native Graphify may emit external endpoint stubs at build time.
    build.mint_external_stubs_in_data(all_data)
    errors=validate_extraction(all_data)
    if errors:raise RuntimeError(str(errors[:15]))
    G=build.build_from_json(all_data,directed=True,root=root)
    communities=cluster.cluster(G,cache_dir=out/"cluster_cache");labels=cluster.label_communities_by_hub(G,communities)
    export.to_json(G,communities,str(out/"graph.json"),force=True,community_labels=labels)
    detection={"total_files":len(gd)+len(resources)+len(standard),"total_words":sum(len(p.read_text(encoding="utf-8",errors="replace").split()) for p in [rels[x] for x in gd+resources]+standard)}
    r=report.generate(G,communities,cluster.score_all(G,communities),labels,analyze.god_nodes(G),analyze.surprising_connections(G,communities),detection,{"input":0,"output":0},root.name)
    (out/"GRAPH_REPORT.md").write_text(r,encoding="utf-8")
    # Compact module-level view: projected static edges only, with their original file:line evidence.
    module_nodes={n["id"]:n for n in nodes.values() if n["kind"]=="file"}
    module_edges=[e for e in edges.values() if e["source"] in module_nodes and e["target"] in module_nodes]
    M=build.build_from_json({"nodes":list(module_nodes.values()),"edges":module_edges},directed=True,root=root)
    cm=cluster.cluster(M);lm=cluster.label_communities_by_hub(M,cm)
    export.to_json(M,cm,str(out/"module_graph.json"),force=True,community_labels=lm)
    meta={"graphify_version":version("graphifyy"),"gd_parser_version":version("tree-sitter-language-pack"),"project_version":re.search(r'config/version="([^"]+)"',(root/"project.godot").read_text()).group(1),"gd_files":len(gd),"gd_files_with_parse_errors":parse_errors,"resource_files":len(resources),"native_code_files":len(standard),"nodes":G.number_of_nodes(),"edges":G.number_of_edges(),"module_nodes":M.number_of_nodes(),"module_edges":M.number_of_edges(),"communities":len(communities),"unresolved_member_call_occurrences":dynamic,"confidence":dict(collections.Counter(d.get("confidence") for _,_,d in G.edges(data=True))),"gd_source_hash":hashlib.sha256("\n".join(f+" "+hashlib.sha256(src[f]).hexdigest() for f in gd).encode()).hexdigest()}
    (out/"COVERAGE.json").write_text(json.dumps(meta,indent=2,ensure_ascii=False),encoding="utf-8");print(json.dumps(meta,ensure_ascii=False))
if __name__=="__main__":main()
