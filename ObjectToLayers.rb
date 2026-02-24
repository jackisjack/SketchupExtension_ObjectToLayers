module ObjectToLayers

  # UI
  
  def self.showMenu
		
	 html = <<-HTML
      <style>
        body { font-family: sans-serif; padding: 12px; }
        fieldset { border: 1px solid #bbb; border-radius: 6px; padding: 10px 12px 12px; margin-bottom: 12px; }
        legend { padding: 0 6px; font-weight: 600; }
        .row { margin: 8px 0; display: flex; align-items: center; gap: 10px; }
        button { padding: 6px 10px; }
		.buttonRow {justify-content: flex-end;}
      </style>

      <!-- PANEL 1 -->
	  
		<fieldset>
		
			<legend>Group by Z</legend>
			
			<div class="row">
				<label for="withBorders">Borders :</label>
				<select id="withBorders">
				  <option value="Y">Yes</option>
				  <option value="N">No</option>
				</select>
			</div>

			<div class="row">
				<label for="withNumber">Numerotation :</label>
				<select id="withNumber">
				  <option value="Y">Yes</option>
				  <option value="N">No</option>
				</select>
			</div>
			
			<div class="row">
				<label>Prefix (1 char max) :</label>
				<input type="text" id="charPrefix" maxlength="1" style="width:40px;" />
			</div>
			
			<div class="row">
				<label>Prefix size (mm) :</label>
				<input type="number" id="charSize" step="1" style="width:40px;" value="6" />
			</div>
			
			<div class="row buttonRow">
				<button id="runGroupByZ">Execute</button>
			</div>
		
		</fieldset>
		
		<fieldset>
		
		    <legend>Flatten</legend>
		
			<div class="row">
				<label>Margin (mm) :</label>
				<input type="number" id="margin" step="1" style="width:40px;" value="20" />
			</div>
			
			<div class="row buttonRow">
				<button id="runFlatten">Execute</button>
			</div>
		
		</fieldset>
		
		<fieldset>
		
		    <legend>Gap repair</legend>
			
			<div class="row buttonRow">
				<button id="runGapRepair">Execute</button>
			</div>
		
		</fieldset>
		
		
        <script>
		
          document.getElementById('runGroupByZ').addEventListener('click', function() {
		  
            const withBorders = document.getElementById('withBorders').value;
			const withNumber = document.getElementById('withNumber').value;
			const charPrefix = document.getElementById('charPrefix').value;
			const charSize = document.getElementById('charSize').value;
			
			
            sketchup.groupByZ(withBorders, charPrefix, charSize, withNumber);
			
          });
		  
		  document.getElementById('runFlatten').addEventListener('click', function() {
		  
			const margin = document.getElementById('margin').value;
            sketchup.flatten_without_join(margin);
			
          });
		  
		  document.getElementById('runGapRepair').addEventListener('click', function() {
		  
            sketchup.gap_repair();
			
          });
		  		  
        </script>
      </div>
    HTML
		
		dlg = UI::HtmlDialog.new(
		  dialog_title: 'Object to Layers',
		  width: 300,
		  height: 600
		)
		dlg.set_html(html)
		
		dlg.add_action_callback("groupByZ") do |_context, withBorders, charPrefix, charSize, withNumber|
		  groupByZ(withBorders, charPrefix, charSize.to_i, withNumber)
		end
		
		dlg.add_action_callback("flatten_without_join") do |_context, margin|
		  flatten_without_join(margin.to_i)
		end
		
		dlg.add_action_callback("gap_repair") do |_context|
		  gap_repair()
		end
		
		dlg.show

  end
  
  # GROUP BY ZEN
  
  def self.groupByZ(withBorders,charPrefix,charSize,withNumber)
	
	model = Sketchup.active_model
	sel = model.selection

	unless sel.length == 1 && sel.first.is_a?(Sketchup::Group)
	  UI.messagebox("Please select only one group.")
	  return
	end

	parent_group = sel.first
	ents = parent_group.entities

	# Récupération des éléments valides
	items = ents.to_a.select { |e| e.is_a?(Sketchup::ComponentInstance) || e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::Face) || e.is_a?(Sketchup::Edge) }

	if items.empty?
	  UI.messagebox("No entities into the selected group (face, edge, group or component).")
	  return
	end

	model.start_operation("Group by Z", true)

	# Regroupement par valeur Z (arrondie pour éviter les flottants)
	groups_by_z = {}

	items.each do |item|
	  bb = item.bounds
	  z = bb.center.z.to_mm.round(0) # arrondi au millimètre (au plus proche)

	  groups_by_z[z] ||= []
	  groups_by_z[z] << item
	end
	
	# Création des sous-groupes
	idGroupe = 0
	groups_by_z.sort_by{|z,list| z }.each do |z, list|
	  
	  new_group = ents.add_group
	  idGroupe = idGroupe + 1
	  new_group.name = "Z = #{idGroupe}"
	  
	  list.each do |item|
		begin
		  # si c'est une arrête
		  if item.is_a?(Sketchup::Edge)
			# Reconstruction de l'arrête dans le groupe créé
			new_group.entities.add_edges([item.start.position, item.end.position])
			item.erase!
		  else
			item.erase!
		  end 
		rescue => e
		  puts e.class
		  puts e.message
		end    
	  end
	  
	  w = new_group.bounds.width
	  h = new_group.bounds.height
	  m1 = new_group.bounds.min
		  
	  # Si un cadre est souhaité
	  if withBorders == "Y"
	  
		# Construction d'un cadre autour de l'ensemble des arrêtes regroupées

		ma = 10.mm
		  
		points = []
		points << [m1.x - ma, m1.y - ma, m1.z]
		points << [m1.x + w + ma, m1.y - ma, m1.z]
		points << [m1.x + w + ma, m1.y + h + ma, m1.z]
		points << [m1.x - ma, m1.y + h + ma, m1.z]
		  
		new_group.entities.add_face(points)
		m1 = new_group.bounds.min # recalcul des coordonnées du min (avec la face incluse donc)
	  
	  end
	  
	  # Construction d'un text avec l'id du groupe (si souhaité)
	  
	  if withNumber == "Y"
	  
		  new_group_text = new_group.entities.add_group
		  new_group_text.entities.add_3d_text(charPrefix + idGroupe.to_s , TextAlignLeft, "Arial",  false, false, charSize.mm, 0.0, 0.0, true, 0.0)
	  
		  # S'il y a un cadre
		  if withBorders == "Y"
		  
			  # Positionnement du texte dans le bord du cadre
			  t = Geom::Transformation.translation([m1.x + 1.mm, m1.y + 1.mm, m1.z]) 
			  new_group_text.transform!(t)
			  
		  else
			
			  # Positionnement du texte dans le bord du cadre
			  t = Geom::Transformation.translation([m1.x + w/2, m1.y + h/2, m1.z]) 
			  new_group_text.transform!(t)
			  
		  end
	  
	  end
	  
	end

	model.commit_operation

	UI.messagebox("Group by Z accomplished !")
	
  end
  
  # FLATTEN WITHOUT JOIN 
  
  def self.flatten_without_join(margin)

	model = Sketchup.active_model
	sel = model.selection

	unless sel.length == 1 && sel.first.is_a?(Sketchup::Group)
	UI.messagebox("Please select only one group.")
	return
	end

	parent_group = sel.first
	ents = parent_group.entities

	# Récupération des groupes et classés par hauteur
	items = ents.to_a.select { |e| e.is_a?(Sketchup::Group) }.sort_by{|e| e.bounds.max.z}

	if items.empty?
	UI.messagebox("No entities into the selected group (face, edge, group or component).")
	return
	end

	model.start_operation("Begin flatten without join", true)

	width_prec = 0.mm
	#margin = 20 # mm
	items.each do |item|
		   
	  m = item.bounds.max
	  n = width_prec + item.bounds.width.to_mm
	  t = Geom::Point3d.new(n.mm, 0.mm, 0.mm)
	  v = t - m
	  t = Geom::Transformation.translation(v)
	  item.transform!(t)      
	  width_prec = width_prec + margin + item.bounds.width.to_mm
	  
	end

	model.commit_operation

	UI.messagebox("Flatten without join accomplished !")

	end
 
  # GAP REPAIR 
  
  def self.gap_repair()
  
	model = Sketchup.active_model
	selection = model.selection

	# 1️ - Vérifier sélection
	unless selection.length == 1 && selection.first.is_a?(Sketchup::Group)
	  UI.messagebox("Please select one group.")
	  return
	end

	parent_group = selection.first

	# 2️ - Vérifier qu'il contient au moins un sous-groupe
	child_groups = parent_group.entities.grep(Sketchup::Group)

	if child_groups.empty?
	  UI.messagebox("Selected group contains no sub-groups.")
	  return
	end

	model.start_operation("Gap Repair", true)

	# 3️ - Itérer sur tous les sous-groupes
	child_groups.each do |child|
	  gap_repair_one_groupe(child)
	end

	model.commit_operation

	UI.messagebox("Gap Repair completed.")

  end
	  
  def self.gap_repair_one_groupe(group)
  
	model = Sketchup.active_model
	selection = model.selection

	return unless group.is_a?(Sketchup::Group)

	model.start_operation("Hole Repair", true)

	# --- préparation visuelle ---
	tag = model.layers["HoleRepair"]
	tag ||= model.layers.add("HoleRepair")

	mat = model.materials["HoleRepair"]
	mat ||= model.materials.add("HoleRepair")
	mat.color = "red"

	# --- vertices à ignorer (échec création ligne) ---
	ignored_vertices = []

	loop do

	# 1️ - recalcul des vertex libres à chaque itération
	free_vertices = []

	group.entities.grep(Sketchup::Edge).each do |edge|
	[edge.start, edge.end].each do |vertex|
	  next if ignored_vertices.include?(vertex)

	  if vertex.valid? && vertex.edges.length == 1
		free_vertices << vertex unless free_vertices.include?(vertex)
	  end
	end
	end

	puts "Vertices libres restants : #{free_vertices.length}"

	break if free_vertices.length < 2

	# 2 - recherche de la paire la plus proche
	min_dist = nil
	best_pair = nil

	free_vertices.each_with_index do |v1, i|
	free_vertices.each_with_index do |v2, j|
	  next if i >= j

	  dist = v1.position.distance(v2.position)

	  if min_dist.nil? || dist < min_dist
		min_dist = dist
		best_pair = [v1, v2]
	  end
	end
	end

	break unless best_pair

	v1, v2 = best_pair

	puts "Tentative connexion : #{v1.position} <-> #{v2.position} (#{min_dist})"

	# 3️ - tentative de création
	new_edge = group.entities.add_line(v1.position, v2.position)

	if new_edge && new_edge.valid?

	# marquage
	# attribut interne plugin
	new_edge.set_attribute("HoleRepair", "generated", true)

	# tag dédié
	new_edge.layer = tag

	# couleur
	new_edge.material = mat

	# Déjà fait :
	ignored_vertices << v1
	ignored_vertices << v2

	else
	# échec → on les ignore
	puts "Impossible de créer la ligne, vertex ignorés."
	ignored_vertices << v1
	ignored_vertices << v2
	end

	end

	model.commit_operation

	puts "Repair terminé."
	
  end
    
end


  
# Ajout d’un menu personnalisé

unless file_loaded?(__FILE__)
UI.menu("Plugins").add_item("Object to Layers") {
ObjectToLayers.showMenu
}
file_loaded(__FILE__)
end